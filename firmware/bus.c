#include "bus.h"
#include "hardware/clocks.h"
#include "hardware/pio.h"
#include "pico/stdlib.h"
#include "rffe.pio.h"

#define SCLK_HZ 100000u
#define TICKS_PER_PERIOD 8u

_Static_assert(RFFE_SCLK != RFFE_SDATA, "SCLK and SDATA must be different");
_Static_assert(RFFE_SCLK >= 0 && RFFE_SCLK < 30 && RFFE_SDATA >= 0 && RFFE_SDATA < 30,
               "Invalid RP2040 GPIO");

static PIO const pio = pio0;
static uint sm, offset;
static pio_sm_config config;

static void reset_bus(void) {
    pio_sm_init(pio, sm, offset, &config);
    pio_sm_set_pindirs_with_mask(pio, sm, 1u << RFFE_SCLK,
                                 (1u << RFFE_SCLK) | (1u << RFFE_SDATA));
    pio_sm_set_pins_with_mask(pio, sm, 0, 1u << RFFE_SCLK);
}

void bus_init(void) {
    sm = pio_claim_unused_sm(pio, true);
    offset = pio_add_program(pio, &rffe_program);
    config = rffe_program_get_default_config(offset);
    sm_config_set_sideset_pins(&config, RFFE_SCLK);
    sm_config_set_set_pins(&config, RFFE_SDATA, 1);
    sm_config_set_out_pins(&config, RFFE_SDATA, 1);
    sm_config_set_in_pins(&config, RFFE_SDATA);
    sm_config_set_out_shift(&config, false, true, 32);
    sm_config_set_in_shift(&config, false, true, 32);
    sm_config_set_clkdiv(&config, (float)clock_get_hz(clk_sys) / (TICKS_PER_PERIOD * SCLK_HZ));

    reset_bus();
    gpio_disable_pulls(RFFE_SCLK);
    gpio_disable_pulls(RFFE_SDATA);
    pio_gpio_init(pio, RFFE_SCLK);
    pio_gpio_init(pio, RFFE_SDATA);
}

void bus_deinit(void) {
    pio_sm_set_enabled(pio, sm, false);
    // The wrapper still clocks the RFFE slave in SPI mode. Keep SCLK low.
    gpio_put(RFFE_SCLK, 0);
    gpio_set_dir(RFFE_SCLK, GPIO_OUT);
    gpio_set_dir(RFFE_SDATA, GPIO_IN);
    gpio_set_function(RFFE_SCLK, GPIO_FUNC_SIO);
    gpio_set_function(RFFE_SDATA, GPIO_FUNC_SIO);
    pio_remove_program(pio, &rffe_program, offset);
    pio_sm_unclaim(pio, sm);
}

bool bus_transfer(bus_op_t op, uint64_t tx, uint64_t *rx) {
    uint64_t stream = bus_stream(op, tx);
    pio_sm_init(pio, sm, offset, &config);
    pio_sm_put(pio, sm, stream >> 32);
    pio_sm_put(pio, sm, (uint32_t)stream);
    absolute_time_t deadline = make_timeout_time_us(2000);
    pio_sm_set_enabled(pio, sm, true);
    // A read autopushes 32 bits and explicitly pushes the last 10.
    unsigned words = op == BUS_READ ? 2 : 1;
    while (pio_sm_get_rx_fifo_level(pio, sm) < words) {
        if (time_reached(deadline)) {
            reset_bus();
            return false;
        }
        tight_loop_contents();
    }
    pio_sm_set_enabled(pio, sm, false);
    *rx = pio_sm_get(pio, sm);
    if (op == BUS_READ) {
        *rx = (*rx << 10) | pio_sm_get(pio, sm);
    }
    return true;
}
