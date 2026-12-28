#include "rffe.h"
#include "bus.h"

static unsigned count_ones(uint64_t value) {
    unsigned count = 0;
    while (value) {
        ++count;
        value &= value - 1;
    }
    return count;
}

static unsigned odd_parity(uint64_t value) {
    return 1u ^ (count_ones(value) & 1u);
}

static unsigned header(unsigned sa, unsigned ra, bool read) {
    // BC=0 | SA[3:0] | RA[3:0] | R/W | P1, MSB first
    unsigned fields = (sa << 5) | (ra << 1) | read;
    return (fields << 1) | odd_parity(fields);
}

static unsigned checksum(unsigned sa, unsigned ra, uint64_t data) {
    // RFFE_Slave.v sums individual bits of SA, RA and the 36-bit payload.
    return (count_ones(sa) + count_ones(ra) + count_ones(data)) & 0xf;
}

rffe_status_t rffe_read(unsigned sa, unsigned ra, rffe_reply_t *reply) {
    if (sa > 15 || (ra > 11 && ra != 15)) {
        return RFFE_ADDRESS;
    }

    uint64_t rx;
    if (!bus_transfer(BUS_READ, header(sa, ra, true), &rx)) {
        return RFFE_TIMEOUT;
    }

    // D[35:0] | P2 | DV | CS[3:0]
    reply->data = rx >> 6;
    reply->valid = (rx >> 4) & 1;
    reply->checksum = rx & 0xf;
    if (!reply->valid) {
        return RFFE_INVALID_DV;
    }
    if (((rx >> 5) & 1) != odd_parity(reply->data)) {
        return RFFE_PARITY;
    }
    if (reply->checksum != checksum(sa, ra, reply->data)) {
        return RFFE_CHECKSUM;
    }
    return RFFE_OK;
}

rffe_status_t rffe_write(unsigned sa, unsigned ra, uint64_t data) {
    if (sa > 15 || ra > 11) {
        return RFFE_ADDRESS;
    }
    if (data >> 36) {
        return RFFE_RANGE;
    }

    uint64_t tx = ((uint64_t)header(sa, ra, false) << 37) | (data << 1) | odd_parity(data);
    uint64_t rx;
    if (!bus_transfer(BUS_WRITE, tx, &rx)) {
        return RFFE_TIMEOUT;
    }
    if (!(rx & 0x10)) {
        return RFFE_INVALID_DV;
    }
    return (rx & 0xf) == checksum(sa, ra, data) ? RFFE_OK : RFFE_CHECKSUM;
}

rffe_status_t rffe_strobe(void) {
    uint64_t unused;
    return bus_transfer(BUS_STROBE, 1, &unused) ? RFFE_OK : RFFE_TIMEOUT;
}
