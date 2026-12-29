#ifndef FRAME_H
#define FRAME_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#define DATA_BYTES 9u
#define FRAME_BYTES 11u
#define FRAME_BITS 88u
#define FIFO_WORDS 3u

/* DATA is ordered [71:64], [63:56], ... [7:0]. */
typedef struct {
    uint8_t header;
    uint8_t data[DATA_BYTES];
    uint8_t reserved;
} WriteFrame;

typedef struct {
    uint8_t header;
    uint8_t data[DATA_BYTES];
    uint8_t r;      /* DOUT tail bit 7 */
    uint8_t temp;   /* DOUT tail bits 6:0; independent of written data */
} ReadFrame;

/* TX: 32 + 32 + 24 bits, last 24 bits occupy the TOP of word 2. */
static inline void pack_write(const WriteFrame *frame, uint32_t words[FIFO_WORDS]) {
    uint8_t b[FRAME_BYTES];
    b[0] = frame->header;
    memcpy(&b[1], frame->data, DATA_BYTES);
    b[10] = frame->reserved;
    memset(words, 0, FIFO_WORDS * sizeof(uint32_t));
    for (size_t i = 0; i < FRAME_BYTES; ++i) {
        words[i / 4] |= (uint32_t)b[i] << (24u - 8u * (i % 4u));
    }
}

/* RX: first 64 bits as two full words, last 24 bits at BOTTOM of word 2. */
static inline void unpack_read(const uint32_t words[FIFO_WORDS], ReadFrame *frame) {
    uint8_t b[FRAME_BYTES];
    for (size_t i = 0; i < 8; ++i) {
        b[i] = (uint8_t)(words[i / 4] >> (24u - 8u * (i % 4u)));
    }
    b[8]  = (uint8_t)(words[2] >> 16);
    b[9]  = (uint8_t)(words[2] >> 8);
    b[10] = (uint8_t)words[2];
    frame->header = b[0];
    memcpy(frame->data, &b[1], DATA_BYTES);
    frame->r = (b[10] >> 7) & 1u;
    frame->temp = b[10] & 0x7fu;
}

static inline bool data_equal_masked(const uint8_t a[DATA_BYTES],
                                     const uint8_t b[DATA_BYTES],
                                     const uint8_t mask[DATA_BYTES]) {
    for (size_t i = 0; i < DATA_BYTES; ++i) {
        if (((a[i] ^ b[i]) & mask[i]) != 0u) return false;
    }
    return true;
}
#endif
