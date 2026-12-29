#pragma once

#include "spi/protocol.h"
#include <stdbool.h>
#include <stddef.h>

#define REPLY_SIZE 48

typedef struct {
    ProtoParser binary;
    char line[48];
    size_t length;
    bool discard;
} command_input_t;

// True for an ASCII reply (USB adds LF). Binary replies go directly to raw USB.
bool command_feed(command_input_t *input, int byte, char reply[REPLY_SIZE]);
