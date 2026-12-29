// Link in place of bus.c to exercise production command parsing and framing.
#include "bus.h"
#include "commands.h"
#include "rffe.h"
#include "mode.h"
#include "spi/bridge.h"
#include "pico/stdlib.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>

static command_input_t input;
static uint64_t response, frame;
static bus_op_t operation;
static unsigned transactions;
static bool timeout;

// The wrapper drives AD2 and AD3 in SPI mode. Check every transition.
#define BIT(n) (1u << (n))
#define RETURNS (BIT(DOUT_PIN) | BIT(CLKOUT_PIN))
#define ADDRESS (RETURNS | BIT(CS_N_PIN) | BIT(CLKIN_PIN))
#define RX_TX (BIT(PIN_RX) | BIT(PIN_TX))
static uint32_t levels, outputs;
static bool rffe_loaded, spi_loaded, settled;
static unsigned binary_packets;
static ProtoParseResult parsed;
static ProtoRequest packet;

void gpio_init_mask(uint32_t mask) { outputs &= ~mask; levels &= ~mask; }
void gpio_set_dir_in_masked(uint32_t mask) { outputs &= ~mask; }
void gpio_set_dir_out_masked(uint32_t mask) {
    if (mask & RX_TX) assert((levels & RX_TX) == BIT(PIN_TX));
    if (mask & RETURNS) assert(settled && (levels & BIT(PIN_PROT)));
    outputs |= mask;
}
void gpio_put_masked(uint32_t mask, uint32_t values) {
    if (mask & BIT(PIN_PROT)) settled = false;
    levels = (levels & ~mask) | (values & mask);
    if (!(levels & BIT(PIN_PROT))) assert(!(outputs & RETURNS));
}
void gpio_put(unsigned pin, bool value) {
    if (pin == PIN_PROT) {
        if (!value) assert((levels & BIT(CS_N_PIN)) && spi_loaded);
    }
    gpio_put_masked(BIT(pin), value ? BIT(pin) : 0);
}
void busy_wait_us_32(uint32_t us) { settled = us > 0; }
void bus_init(void) {
    assert(!spi_loaded && !rffe_loaded);
    assert((outputs & RX_TX) == RX_TX);
    assert((outputs & ADDRESS) == ADDRESS && !(levels & ADDRESS));
    rffe_loaded = true;
}
void bus_deinit(void) { assert(rffe_loaded); rffe_loaded = false; }
void spi_start(void) {
    assert(!spi_loaded && !rffe_loaded && !(outputs & RETURNS));
    spi_loaded = true;
}
void spi_stop(void) { assert(spi_loaded); spi_loaded = false; }
void spi_receive(ProtoParseResult result, const ProtoRequest *req, bool selected) {
    assert(selected == spi_loaded);
    parsed = result;
    packet = *req;
    ++binary_packets;
}

bool bus_transfer(bus_op_t op, uint64_t tx, uint64_t *rx) {
    assert(rffe_loaded && !spi_loaded);
    ++transactions;
    operation = op;
    frame = tx;
    *rx = response;
    return !timeout;
}

static void check(const char *line, const char *expected, unsigned count) {
    char reply[REPLY_SIZE];
    transactions = 0;
    while (*line) {
        bool ready = command_feed(&input, *line++, reply);
        assert(ready == (*line == 0));
    }
    assert(strcmp(reply, expected) == 0);
    assert(transactions == count);
}

static void vector(bus_op_t op, uint64_t tx) {
    assert(op == operation && tx == frame);
    // Send the actual driver FIFO payload to the optional PIO test.
    printf("%d %016" PRIx64 " %" PRIx64 " %" PRIx64 "\n",
           op, bus_stream(operation, frame), tx, response);
}

static void check_packet(uint8_t *bytes, size_t n, ProtoParseResult expected) {
    char reply[REPLY_SIZE];
    binary_packets = 0;
    for (size_t i = 0; i < n; ++i) {
        assert(!command_feed(&input, bytes[i], reply));
    }
    assert(binary_packets == 1 && parsed == expected);
}

static void test_switching(void) {
    mode_init();
    assert((levels & RX_TX) == BIT(PIN_TX));
    for (unsigned mask = 0; mask < 4; ++mask) {
        char cmd[32];
        unsigned rx = mask & 1, tx = mask >> 1;
        uint32_t expected = (rx << PIN_RX) | (tx << PIN_TX);
        snprintf(cmd, sizeof cmd, "MODE,RFFE,%u,%u\n", rx, tx);
        check(cmd, "OK,MODE,RFFE", 0);
        assert((levels & RX_TX) == expected && (levels & BIT(PIN_PROT)));
        snprintf(cmd, sizeof cmd, "MODE,SPI,%u,%u\n", rx, tx);
        check(cmd, "OK,MODE,SPI", 0);
        assert((levels & RX_TX) == expected && !(levels & BIT(PIN_PROT)));
        check("MODE,RFFE,0,2\n", "ERR,FORMAT", 0);
        check("MODE,RFFE,1\n", "ERR,FORMAT", 0);
        assert((levels & RX_TX) == expected && spi_loaded);
        // Change values without switching protocols, then switch with no pin fields.
        check("MODE,SPI,1,0\n", "OK,MODE,SPI", 0);
        check("MODE,RFFE\n", "OK,MODE,RFFE", 0);
        assert((levels & RX_TX) == BIT(PIN_RX));
    }
    check("MODE,INVALID\n", "ERR,COMMAND", 0);
    for (int i = 0; i < 10; ++i) {
        check("MODE,SPI\n", "OK,MODE,SPI", 0);
        check("MODE,SPI\r\n", "OK,MODE,SPI", 0);
        assert(spi_loaded && !(levels & BIT(PIN_PROT)));
        check("STROBE\n", "ERR,MODE", 0);
        check("WRITE,0,2,123456789\n", "ERR,MODE", 0);
        uint8_t ping[] = {0xaa, 0x55, 1, 0, 0x15};
        check_packet(ping, sizeof ping, PROTO_PARSE_READY);
        assert(packet.cmd == PROTO_CMD_PING && !packet.len);
        // LF, SOF and ASCII inside valid binary payloads are ordinary data.
        uint8_t xfer[] = {0xaa,0x55,2,12, 1,10,0xaa,0x55,'M','O','D','E',0,255,0,2, 0};
        xfer[16] = proto_crc8(xfer+2, 14);
        check_packet(xfer, sizeof xfer, PROTO_PARSE_READY);
        assert(packet.len == 12 && !memcmp(packet.payload, xfer+4, 12));
        WriteFrame wf;
        uint32_t words[3];
        proto_unpack_write_frame(packet.payload, &wf);
        pack_write(&wf, words);
        assert(words[0] == 0x010aaa55 && words[1] == 0x4d4f4445 && words[2] == 0x00ff0000);
        xfer[16] ^= 1;
        check_packet(xfer, sizeof xfer, PROTO_PARSE_ERR_CRC);
        // An explicit RFFE command overrides the last SPI transfer's controls.
        mode_set_controls(true, false);
        check("MODE,RFFE,0,1\n", "OK,MODE,RFFE", 0);
        assert((levels & RX_TX) == BIT(PIN_TX));
        check("MODE,RFFE\n", "OK,MODE,RFFE", 0);
        assert(rffe_loaded && (levels & BIT(PIN_PROT)));
    }
}

int main(void) {
    test_switching();
    check("PING\n", "OK,PONG", 0);
    check("STATUS\r\n", "OK,STATUS,READY", 0);
    check("WRITE,15,12,000000000\n", "ERR,ADDRESS", 0);
    check("WRITE,0,15,000000001\n", "ERR,ADDRESS", 0);
    check("READ,16,0\n", "ERR,ADDRESS", 0);
    check("READ,1,14\n", "ERR,ADDRESS", 0);
    check("READ,0,2,\n", "ERR,FORMAT", 0);
    check("READ,,2\n", "ERR,FORMAT", 0);
    check("WRITE,0,2,12345678\n", "ERR,FORMAT", 0);
    check("WRITE,0,2,123456789A\n", "ERR,FORMAT", 0);
    check("WRITE,0,2,12345678G\n", "ERR,FORMAT", 0);
    check("STROBE,0\n", "ERR,COMMAND", 0);
    check("01234567890123456789012345678901234567890123456789STROBE\n", "ERR,LINE", 0);
    char reply[REPLY_SIZE];
    assert(!command_feed(&input, 0, reply));
    check("STROBE\n", "ERR,LINE", 0);
    assert(rffe_write(0, 0, UINT64_C(1) << 36) == RFFE_RANGE);

    response = 0x10;
    check("WRITE,0,0,000000000\n", "OK,WRITE,0,0", 1);
    vector(BUS_WRITE, 0x2000000001);
    response = 0x1b;
    check("WRITE,15,11,FFFFFFFFF\n", "OK,WRITE,15,11", 1);
    vector(BUS_WRITE, 0x7d9fffffffff);
    response = 0x13;
    check("WRITE,10,5,a12345678\n", "OK,WRITE,10,5", 1);
    vector(BUS_WRITE, 0x52b42468acf0);
    response = 0;
    check("STROBE\n", "OK,STROBE", 1);
    vector(BUS_STROBE, 1);

    response = 0x2848d159e13;
    check("READ,10,5\n", "OK,READ,10,5,A12345678,1,3", 1);
    vector(BUS_READ, 0x296);
    response = 0x1578;
    check("READ,0,15\n", "OK,READ,0,15,000000055,1,8", 1);
    vector(BUS_READ, 0x03e);
    response = 0x3fffffffffb;
    check("READ,15,11\n", "OK,READ,15,11,FFFFFFFFF,1,B", 1);
    vector(BUS_READ, 0x3ef);
    response = 0x30;
    check("READ,0,0\n", "OK,READ,0,0,000000000,1,0", 1);
    vector(BUS_READ, 0x002);

    // 2 + 2 + 18 one bits -> 22 mod 16 = 6. The old numeric sum was 8.
    response = 0x16;
    check("WRITE,10,9,555555555\n", "OK,WRITE,10,9", 1);
    response = 0x15555555576;
    check("READ,10,9\n", "OK,READ,10,9,555555555,1,6", 1);
    response = 0x18;
    check("WRITE,10,9,555555555\n", "ERR,CHECKSUM", 1);
    response = 0x15555555578;
    check("READ,10,9\n", "ERR,CHECKSUM", 1);

    response = 0;
    check("READ,0,0\n", "OK,READ,0,0,000000000,0,0", 1);
    check("WRITE,0,0,000000000\n", "ERR,DV", 1);
    response = 0x11;
    check("WRITE,0,0,000000000\n", "ERR,CHECKSUM", 1);
    response = 0x10;
    check("READ,0,0\n", "ERR,PARITY", 1);
    response = 0x31;
    check("READ,0,0\n", "ERR,CHECKSUM", 1);
    timeout = true;
    check("READ,0,0\n", "ERR,TIMEOUT", 1);
    check("WRITE,0,0,000000000\n", "ERR,TIMEOUT", 1);
    check("STROBE\n", "ERR,TIMEOUT", 1);
}
