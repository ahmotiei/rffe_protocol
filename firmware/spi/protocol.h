#ifndef PROTOCOL_H
#define PROTOCOL_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "frame.h"

/* Host -> Pico request framing:
 *   [0]        0xAA (SOF1)
 *   [1]        0x55 (SOF2)
 *   [2]        cmd
 *   [3]        len (0..PROTO_MAX_PAYLOAD)
 *   [4..4+len) payload
 *   [4+len]    crc8 over bytes [2 .. 4+len-1]
 *
 * Pico -> Host response framing:
 *   [0]        0x55 (RESP_SOF1)
 *   [1]        0xAA (RESP_SOF2)
 *   [2]        cmd
 *   [3]        status
 *   [4]        len (0..PROTO_MAX_PAYLOAD)
 *   [5..5+len) payload
 *   [5+len]    crc8 over bytes [2 .. 5+len-1]
 */

#define PROTO_REQ_SOF1          0xAAu
#define PROTO_REQ_SOF2          0x55u
#define PROTO_RESP_SOF1         0x55u
#define PROTO_RESP_SOF2         0xAAu

#define PROTO_CMD_PING          0x01u
#define PROTO_CMD_XFER          0x02u

#define PROTO_PING_REQ_LEN      0u
#define PROTO_PING_RESP_LEN     5u   /* uint32_t serial_hz (LE) + uint8_t write_clkout_edges */
#define PROTO_XFER_REQ_LEN      FRAME_BYTES /* 11: header[1], data[9], reserved[1] */
#define PROTO_XFER_RESP_LEN     FRAME_BYTES /* 11: header[1], data[9], tail[1] ((r<<7)|temp) */

#define PROTO_MAX_PAYLOAD       16u
#define PROTO_MAX_RESP_BYTES    (6u + PROTO_MAX_PAYLOAD)

typedef enum {
    PROTO_STATUS_OK                = 0x00u,
    PROTO_STATUS_BUS_IDLE_TIMEOUT  = 0x01u,
    PROTO_STATUS_BUS_FRAME_TIMEOUT = 0x02u,
    PROTO_STATUS_BUS_CLOCK_TIMEOUT = 0x03u,
    PROTO_STATUS_ERR_BAD_CRC       = 0x10u,
    PROTO_STATUS_ERR_BAD_CMD       = 0x11u,
    PROTO_STATUS_ERR_BAD_LEN       = 0x12u,
    PROTO_STATUS_ERR_INIT_FAILED   = 0x13u
} ProtoStatus;

typedef enum {
    PROTO_PARSE_INCOMPLETE = 0,
    PROTO_PARSE_READY,
    PROTO_PARSE_ERR_LEN,
    PROTO_PARSE_ERR_CRC
} ProtoParseResult;

typedef enum {
    PROTO_ST_SOF1 = 0,
    PROTO_ST_SOF2,
    PROTO_ST_CMD,
    PROTO_ST_LEN,
    PROTO_ST_PAYLOAD,
    PROTO_ST_CRC
} ProtoRxState;

typedef struct {
    uint8_t cmd;
    uint8_t len;
    uint8_t payload[PROTO_MAX_PAYLOAD];
} ProtoRequest;

typedef struct {
    ProtoRxState state;
    uint8_t cmd;
    uint8_t len;
    uint8_t idx;
    uint8_t payload[PROTO_MAX_PAYLOAD];
} ProtoParser;

/* CRC-8/SMBUS: polynomial 0x07, init 0x00, no reflection, no final XOR. */
static inline uint8_t proto_crc8_update(uint8_t crc, uint8_t byte) {
    crc ^= byte;
    for (unsigned bit = 0; bit < 8u; ++bit) {
        if (crc & 0x80u) {
            crc = (uint8_t)((crc << 1u) ^ 0x07u);
        } else {
            crc = (uint8_t)(crc << 1u);
        }
    }
    return crc;
}

static inline uint8_t proto_crc8(const uint8_t *data, size_t len) {
    uint8_t crc = 0x00u;
    for (size_t i = 0; i < len; ++i) {
        crc = proto_crc8_update(crc, data[i]);
    }
    return crc;
}

static inline void proto_parser_reset(ProtoParser *p) {
    p->state = PROTO_ST_SOF1;
    p->cmd = 0u;
    p->len = 0u;
    p->idx = 0u;
}

static inline ProtoParseResult proto_parser_feed(ProtoParser *p, uint8_t byte, ProtoRequest *out) {
    switch (p->state) {
        case PROTO_ST_SOF1:
            if (byte == PROTO_REQ_SOF1) {
                p->state = PROTO_ST_SOF2;
            }
            return PROTO_PARSE_INCOMPLETE;

        case PROTO_ST_SOF2:
            if (byte == PROTO_REQ_SOF2) {
                p->state = PROTO_ST_CMD;
            } else if (byte != PROTO_REQ_SOF1) {
                p->state = PROTO_ST_SOF1;
            }
            return PROTO_PARSE_INCOMPLETE;

        case PROTO_ST_CMD:
            p->cmd = byte;
            p->state = PROTO_ST_LEN;
            return PROTO_PARSE_INCOMPLETE;

        case PROTO_ST_LEN:
            if (byte > PROTO_MAX_PAYLOAD) {
                out->cmd = p->cmd;
                out->len = byte;
                proto_parser_reset(p);
                return PROTO_PARSE_ERR_LEN;
            }
            p->len = byte;
            p->idx = 0u;
            p->state = (byte == 0u) ? PROTO_ST_CRC : PROTO_ST_PAYLOAD;
            return PROTO_PARSE_INCOMPLETE;

        case PROTO_ST_PAYLOAD:
            p->payload[p->idx++] = byte;
            if (p->idx == p->len) {
                p->state = PROTO_ST_CRC;
            }
            return PROTO_PARSE_INCOMPLETE;

        case PROTO_ST_CRC: {
            uint8_t crc = 0x00u;
            crc = proto_crc8_update(crc, p->cmd);
            crc = proto_crc8_update(crc, p->len);
            for (uint8_t i = 0u; i < p->len; ++i) {
                crc = proto_crc8_update(crc, p->payload[i]);
            }
            out->cmd = p->cmd;
            out->len = p->len;
            if (p->len > 0u) {
                memcpy(out->payload, p->payload, p->len);
            }
            proto_parser_reset(p);
            return (byte == crc) ? PROTO_PARSE_READY : PROTO_PARSE_ERR_CRC;
        }
    }
    proto_parser_reset(p);
    return PROTO_PARSE_INCOMPLETE;
}

static inline size_t proto_encode_response(uint8_t out[PROTO_MAX_RESP_BYTES],
                                           uint8_t cmd,
                                           uint8_t status,
                                           const uint8_t *payload,
                                           uint8_t len) {
    if (len > PROTO_MAX_PAYLOAD) {
        len = 0u;
        status = PROTO_STATUS_ERR_BAD_LEN;
    }
    out[0] = PROTO_RESP_SOF1;
    out[1] = PROTO_RESP_SOF2;
    out[2] = cmd;
    out[3] = status;
    out[4] = len;
    if (len > 0u && payload != NULL) {
        memcpy(&out[5], payload, len);
    }
    out[5u + len] = proto_crc8(&out[2], (size_t)(3u + len));
    return (size_t)(6u + len);
}

static inline void proto_unpack_write_frame(const uint8_t payload[PROTO_XFER_REQ_LEN],
                                            WriteFrame *wf) {
    wf->header = payload[0];
    memcpy(wf->data, &payload[1], DATA_BYTES);
    wf->reserved = payload[10];
}

static inline void proto_pack_read_frame(const ReadFrame *rf,
                                         uint8_t payload[PROTO_XFER_RESP_LEN]) {
    payload[0] = rf->header;
    memcpy(&payload[1], rf->data, DATA_BYTES);
    payload[10] = (uint8_t)(((rf->r & 1u) << 7u) | (rf->temp & 0x7Fu));
}

static inline void proto_pack_ping_payload(uint32_t serial_hz,
                                           uint8_t write_clkout_edges,
                                           uint8_t payload[PROTO_PING_RESP_LEN]) {
    payload[0] = (uint8_t)(serial_hz & 0xFFu);
    payload[1] = (uint8_t)((serial_hz >> 8u) & 0xFFu);
    payload[2] = (uint8_t)((serial_hz >> 16u) & 0xFFu);
    payload[3] = (uint8_t)((serial_hz >> 24u) & 0xFFu);
    payload[4] = write_clkout_edges;
}

#endif
