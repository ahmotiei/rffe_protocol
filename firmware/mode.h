#pragma once

#include <stdbool.h>

// Boot in RFFE mode. Switch only between complete USB requests.
void mode_init(void);
void mode_set_controls(bool rx, bool tx);
void mode_select(bool spi);
bool mode_is_spi(void);
