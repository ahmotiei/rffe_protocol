#pragma once

#include <stdbool.h>
#include <stdint.h>

typedef enum {
    RFFE_OK, RFFE_ADDRESS, RFFE_RANGE, RFFE_TIMEOUT,
    RFFE_INVALID_DV, RFFE_PARITY, RFFE_CHECKSUM
} rffe_status_t;

typedef struct {
    uint64_t data;
    bool valid;
    uint8_t checksum;
} rffe_reply_t;

rffe_status_t rffe_read(unsigned sa, unsigned ra, rffe_reply_t *reply);
rffe_status_t rffe_write(unsigned sa, unsigned ra, uint64_t data);
rffe_status_t rffe_strobe(void);
