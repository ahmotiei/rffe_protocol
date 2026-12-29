"""Check the SPI TX and RX programs assembled by CMake, without a board."""
from collections import deque
from pathlib import Path
import re
import sys

from pioemu import State, emulate

build = Path(sys.argv[1] if len(sys.argv) > 1 else "build")
header = (build / "custom_serial.pio.h").read_text()


def program(name):
    instructions = header.split(name + "_program_instructions[] = {")[1].split("};")[0]
    return [int(word, 16) for word in re.findall(r"^\s*(0x[0-9a-fA-F]{4}),", instructions, re.M)]


frame = 0x010AAA554D4F444500FF00
words = [frame >> 56, (frame >> 24) & 0xFFFFFFFF, frame & 0xFFFFFF]
# CLKIN, CS_N and DIN occupy emulator pins 0, 1 and 2.
tx = State(pin_directions=7, pin_values=2,
           transmit_fifo=deque([87, words[0], words[1], words[2] << 8]))
edges, selects = [], []
for a, b in emulate(program("serial_tx"), initial_state=tx, shift_osr_right=False,
                    auto_pull=True, side_set_base=0, side_set_count=2,
                    set_base=2, set_count=1, out_base=2, out_count=1,
                    stop_when=lambda _, s: s.clock > 1600 or s.program_counter == 14):
    if (a.pin_values ^ b.pin_values) & 2:
        selects.append(a.clock)
    if not a.pin_values & 1 and b.pin_values & 1:
        assert not b.pin_values & 2
        edges.append((a.clock, (b.pin_values >> 2) & 1))
assert len(selects) == 3 and selects[2] - selects[1] == 8
assert len(edges) == 176
assert [bit for _, bit in edges] == [int(x) for x in f"{frame:088b}"] + [0] * 88
for phase in (edges[:88], edges[88:]):
    assert all(y[0] - x[0] == 8 for x, y in zip(phase, phase[1:]))


def source(t: int):
    # Forward 88 write clocks first, then return data on the next 88.
    index = t // 20
    clock = int(t % 20 >= 10 and index < 176)
    bit = (frame >> (175 - index)) & 1 if 88 <= index < 176 else 0
    return (clock << 1) | bit


rx = State(pin_directions=0, transmit_fifo=deque([88]))
for _, state in emulate(program("serial_rx"), initial_state=rx, shift_isr_right=False,
                        shift_osr_right=False, input_source=source,
                        stop_when=lambda _, s: s.clock > 3650 or len(s.receive_fifo) == 3):
    pass
assert list(state.receive_fifo) == words
print("SPI TX, CS gap and RX passed")
