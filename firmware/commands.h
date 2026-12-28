#pragma once

#include <stdbool.h>
#include <stddef.h>

#define REPLY_SIZE 48

typedef struct {
    char line[48];
    size_t length;
    bool discard;
} command_input_t;

// True only when a complete reply is ready. The USB layer adds the LF.
bool command_feed(command_input_t *input, int byte, char reply[REPLY_SIZE]);
