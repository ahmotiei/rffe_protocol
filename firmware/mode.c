#include "mode.h"
#include "bus.h"
#include "spi/bridge.h"
#include "pico/stdlib.h"

#define PIN(n) (1u << (n))
#define RX_TX_PINS (PIN(PIN_RX) | PIN(PIN_TX))
#define CONTROL_PINS (RX_TX_PINS | PIN(PIN_PROT))
#define SPI_PINS (PIN(CLKIN_PIN) | PIN(CS_N_PIN) | PIN(DIN_PIN) | PIN(DOUT_PIN) | PIN(CLKOUT_PIN))
#define RETURN_PINS (PIN(DOUT_PIN) | PIN(CLKOUT_PIN))
_Static_assert(!(CONTROL_PINS & SPI_PINS), "SPI and control pins overlap");
_Static_assert(!((PIN(RFFE_SCLK) | PIN(RFFE_SDATA)) & (CONTROL_PINS | SPI_PINS)),
               "RFFE pins overlap SPI or control pins");

static bool spi_active;

bool mode_is_spi(void) {
    return spi_active;
}

void mode_set_controls(bool rx, bool tx) {
    // Update both outputs in one write, independently of protocol selection.
    gpio_put_masked(RX_TX_PINS, (rx ? PIN(PIN_RX) : 0) | (tx ? PIN(PIN_TX) : 0));
}

static void start_rffe(void) {
    gpio_put(PIN_PROT, 1);
    gpio_set_dir_out_masked(PIN(PIN_PROT));
    // Let the wrapper tri-state its two SPI outputs before driving AD2/AD3.
    busy_wait_us_32(10);
    gpio_put_masked(SPI_PINS, 0);
    gpio_set_dir_out_masked(RETURN_PINS);
    bus_init();
}

void mode_init(void) {
    gpio_init_mask(SPI_PINS | CONTROL_PINS);
    // Preload the power-on defaults only once, before enabling the outputs.
    mode_set_controls(false, true);
    gpio_set_dir_out_masked(RX_TX_PINS);
    // Keep CS inactive while the target may still be in SPI mode.
    gpio_put(CS_N_PIN, 1);
    gpio_set_dir_out_masked(PIN(CS_N_PIN) | PIN(CLKIN_PIN) | PIN(DIN_PIN));
    start_rffe();
}

void mode_select(bool spi) {
    if (spi == spi_active) return;
    // The RFFE and SPI TX programs cannot both fit in PIO0's 32 instructions.
    if (spi) {
        bus_deinit();
        gpio_set_dir_in_masked(RETURN_PINS);
        gpio_put(CS_N_PIN, 1);
        spi_start();
        busy_wait_us_32(10);
        gpio_put(PIN_PROT, 0);
        busy_wait_us_32(10);
    } else {
        spi_stop();
        start_rffe();
    }
    spi_active = spi;
}
