// Link in place of bus.c to exercise production command parsing and framing.
#include "bus.h"
#include "commands.h"
#include "rffe.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>

static command_input_t input;
static uint64_t response, frame;
static bus_op_t operation;
static unsigned transactions;
static bool timeout;

bool bus_transfer(bus_op_t op, uint64_t tx, uint64_t *rx) {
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

int main(void) {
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
