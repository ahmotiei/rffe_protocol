#pragma once

#include <stdbool.h>
#include <stdint.h>

typedef enum { BUS_READ = 0, BUS_STROBE = 1, BUS_WRITE = 2 } bus_op_t;

void bus_init(void);
void bus_deinit(void);
// Right-aligned, MSB first. Returns false on hardware timeout.
bool bus_transfer(bus_op_t op, uint64_t tx, uint64_t *rx);

// rffe.pio reads this prefix directly into its X and Y registers.
static inline uint64_t bus_stream(bus_op_t op, uint64_t tx) {
    // Pack X (5), Y (2), and the complete frame into the 4-word FIFO.
    // The strobe's second bit is zero so SDATA goes low before release.
    unsigned bits = op == BUS_READ ? 11 : op == BUS_WRITE ? 48 : 1;
    unsigned pairs = (bits - 1) / 2;
    return ((uint64_t)pairs << 59) | ((uint64_t)op << 57) | (tx << (57 - bits));
}
