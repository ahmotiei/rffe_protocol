#pragma once
#include <stdint.h>

// Host-only GPIO model for mode.c.
#define RFFE_SCLK 10
#define RFFE_SDATA 11
void gpio_init_mask(uint32_t mask);
void gpio_put(unsigned pin, bool value);
void gpio_put_masked(uint32_t mask, uint32_t values);
void gpio_set_dir_out_masked(uint32_t mask);
void gpio_set_dir_in_masked(uint32_t mask);
void busy_wait_us_32(uint32_t us);
