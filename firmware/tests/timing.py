"""Run from firmware/ after building the firmware and tests/host.c."""
from collections import deque
from pathlib import Path
from subprocess import check_output
import sys

from pioemu import State, emulate


def verify(program, op, stream, frame, reply):
    # Remap the pins for pioemu: SDATA bit 0, SCLK bit 1.
    tx_count, rx_count = [(11, 42), (1, 0), (48, 5)][op]
    state = State(pin_directions=2, transmit_fifo=deque([stream >> 32, stream & 0xFFFFFFFF]))
    release = None
    edges, changes, samples, driven, starts = [], [], [], [], []

    def slave(tick: int):
        # Launch on the first edge 3/4 T after release, change every half
        # period. IN on the next edge still sees the previous bit.
        if release is None:
            return 0
        index = (tick - release - 6 - 1) // 4
        if 0 <= index < rx_count:
            return (reply >> (rx_count - index - 1)) & 1
        return 0

    trace = emulate(
        program, initial_state=state, input_source=slave,
        stop_when=lambda _, s: s.clock > 400 or len(s.receive_fifo) == (2 if op == 0 else 1),
        auto_pull=True, auto_push=True, shift_isr_right=False, shift_osr_right=False,
        set_count=1, out_count=1, side_set_base=1, side_set_count=1,
    )
    for before, after in trace:
        tick = before.clock
        changed = before.pin_values ^ after.pin_values
        if before.pin_directions & 1 and not after.pin_directions & 1:
            assert release is None
            release = tick
        if after.pin_directions & 1 and changed & 1:
            (changes if edges else starts).append(tick)
        if changed & 2:
            edges.append(tick)
            if after.pin_directions & 1:
                driven.append(after.pin_values & 1)
        if program[before.program_counter] >> 13 == 2:  # IN
            samples.append(tick)

    assert len(starts) == 2 and starts[1] - starts[0] == 4
    assert edges[0] - starts[1] >= 4
    assert all(b - a == 4 for a, b in zip(edges, edges[1:]))
    assert all((t - edges[0]) % 4 == 2 for t in changes)
    expected = [0] + [int(c) for c in f"{frame:0{tx_count}b}"]
    if op == 1:
        expected.append(0)
    assert driven == expected
    assert release == edges[len(driven) - 1] + 2
    assert after.pin_directions == 2 and not after.pin_values & 2
    if rx_count:
        assert len(edges) == 56
        assert edges[-rx_count - 1] == release + 6
        assert samples == edges[-rx_count:]
    else:
        assert len(edges) == 4 and not samples
    words = [reply >> 10, reply & 1023] if op == 0 else [reply]
    assert list(after.receive_fifo) == words


if __name__ == "__main__":
    assembler = sys.argv[1] if len(sys.argv) > 1 else Path("build/pioasm-install/pioasm/pioasm")
    code = check_output([assembler, "-o", "hex", "rffe.pio"], text=True)
    vectors = check_output(["build/host"], text=True).splitlines()
    for vector in vectors:
        verify([int(i, 16) for i in code.split()], *(int(i, 16) for i in vector.split()))
    print(f"Host checks and {len(vectors)} PIO timing vectors passed")
