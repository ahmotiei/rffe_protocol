#include "commands.h"
#include "rffe.h"
#include "mode.h"
#include "spi/bridge.h"
#include <stdio.h>
#include <string.h>

static bool address(const char **cursor, unsigned *value) {
    const char *p = *cursor;
    if (*p < '0' || *p > '9') {
        return false;
    }
    *value = *p++ - '0';
    if (*p >= '0' && *p <= '9') {
        *value = 10 * *value + (*p++ - '0');
    }
    *cursor = p;
    return true;
}

static bool hex36(const char *p, uint64_t *value) {
    if (strlen(p) != 9) {
        return false;
    }
    *value = 0;
    for (; *p; ++p) {
        unsigned digit;
        if (*p >= '0' && *p <= '9') {
            digit = *p - '0';
        } else if (*p >= 'A' && *p <= 'F') {
            digit = *p - 'A' + 10;
        } else if (*p >= 'a' && *p <= 'f') {
            digit = *p - 'a' + 10;
        } else {
            return false;
        }
        *value = (*value << 4) | digit;
    }
    return true;
}

static const char *error_reply(rffe_status_t status) {
    switch (status) {
        case RFFE_ADDRESS:    return "ERR,ADDRESS";
        case RFFE_RANGE:      return "ERR,RANGE";
        case RFFE_TIMEOUT:    return "ERR,TIMEOUT";
        case RFFE_INVALID_DV: return "ERR,DV";
        case RFFE_PARITY:     return "ERR,PARITY";
        case RFFE_CHECKSUM:   return "ERR,CHECKSUM";
        default:              return "ERR,INTERNAL";
    }
}

static void register_command(const char *p, bool read, char *reply) {
    unsigned sa, ra;
    if (!address(&p, &sa) || *p++ != ',' || !address(&p, &ra)) {
        strcpy(reply, "ERR,FORMAT");
        return;
    }
    if (read) {
        if (*p != '\0') {
            strcpy(reply, "ERR,FORMAT");
            return;
        }
        rffe_reply_t r;
        rffe_status_t status = rffe_read(sa, ra, &r);
        // The MATLAB script raises DataNotValid itself for a READ with DV=0.
        if (status == RFFE_OK || status == RFFE_INVALID_DV) {
            snprintf(reply, REPLY_SIZE, "OK,READ,%u,%u,%X%08X,%u,%X", sa, ra,
                     (unsigned)(r.data >> 32), (unsigned)r.data,
                     (unsigned)r.valid, (unsigned)r.checksum);
        } else {
            strcpy(reply, error_reply(status));
        }
    } else {
        uint64_t data;
        if (*p != ',' || !hex36(p + 1, &data)) {
            strcpy(reply, "ERR,FORMAT");
            return;
        }
        rffe_status_t status = rffe_write(sa, ra, data);
        if (status == RFFE_OK) {
            snprintf(reply, REPLY_SIZE, "OK,WRITE,%u,%u", sa, ra);
        } else {
            strcpy(reply, error_reply(status));
        }
    }
}

static void select_protocol(const char *args, char *reply) {
    bool spi = strncmp(args, "SPI", 3) == 0;
    if (!spi && strncmp(args, "RFFE", 4) != 0) {
        strcpy(reply, "ERR,COMMAND");
        return;
    }
    const char *pins = args + (spi ? 3 : 4);
    // Legacy MODE commands without RX,TX leave the current outputs alone.
    if (*pins) {
        if (strlen(pins) != 4 || pins[0] != ',' || pins[2] != ',' ||
            (pins[1] != '0' && pins[1] != '1') || (pins[3] != '0' && pins[3] != '1')) {
            strcpy(reply, "ERR,FORMAT");
            return;
        }
        mode_set_controls(pins[1] == '1', pins[3] == '1');
    }
    mode_select(spi);
    strcpy(reply, spi ? "OK,MODE,SPI" : "OK,MODE,RFFE");
}

static void execute(const char *line, char *reply) {
    if (strncmp(line, "MODE,", 5) == 0) {
        select_protocol(line + 5, reply);
    } else if (strcmp(line, "PING") == 0) {
        strcpy(reply, "OK,PONG");
    } else if (strcmp(line, "STATUS") == 0) {
        strcpy(reply, "OK,STATUS,READY");
    } else if (mode_is_spi()) {
        strcpy(reply, "ERR,MODE");
    } else if (strcmp(line, "STROBE") == 0) {
        rffe_status_t status = rffe_strobe();
        strcpy(reply, status == RFFE_OK ? "OK,STROBE" : error_reply(status));
    } else if (strncmp(line, "READ,", 5) == 0) {
        register_command(line + 5, true, reply);
    } else if (strncmp(line, "WRITE,", 6) == 0) {
        register_command(line + 6, false, reply);
    } else {
        strcpy(reply, "ERR,COMMAND");
    }
}

bool command_feed(command_input_t *input, int byte, char reply[REPLY_SIZE]) {
    // A binary frame owns every byte through its CRC, including embedded LF.
    if (input->binary.state != PROTO_ST_SOF1 ||
        (byte == PROTO_REQ_SOF1 && !input->length && !input->discard)) {
        ProtoRequest req;
        ProtoParseResult result = proto_parser_feed(&input->binary, (uint8_t)byte, &req);
        if (result != PROTO_PARSE_INCOMPLETE) {
            spi_receive(result, &req, mode_is_spi());
        }
        return false;
    }
    if (byte != '\n') {
        if (input->length >= sizeof(input->line) - 1 ||
            (byte != '\r' && (byte < 32 || byte > 126))) {
            input->discard = true;
        } else if (!input->discard) {
            input->line[input->length++] = (char)byte;
        }
        return false;
    }
    if (input->discard) {
        strcpy(reply, "ERR,LINE");
    } else {
        if (input->length && input->line[input->length - 1] == '\r') {
            --input->length;
        }
        input->line[input->length] = '\0';
        execute(input->line, reply);
    }
    input->length = 0;
    input->discard = false;
    return true;
}
