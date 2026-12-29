#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include "pico/stdlib.h"
#include "pico/stdio.h"
#include "pico/stdio_usb.h"
#include "hardware/pio.h"
#include "hardware/clocks.h"
#include "custom_serial.pio.h"
#include "bridge.h"

#define SERIAL_HZ              100000u
#define WRITE_CLKOUT_EDGES     FRAME_BITS
#define READ_TIMEOUT_MARGIN_US 100000u

_Static_assert(CS_N_PIN == CLKIN_PIN + 1, "CS_N must follow CLKIN");
_Static_assert(CLKOUT_PIN == DOUT_PIN + 1, "CLKOUT must follow DOUT");
_Static_assert(DIN_PIN != CLKIN_PIN && DIN_PIN != CS_N_PIN &&
               DIN_PIN != DOUT_PIN && DIN_PIN != CLKOUT_PIN &&
               DOUT_PIN != CLKIN_PIN && DOUT_PIN != CS_N_PIN &&
               CLKOUT_PIN != CLKIN_PIN && CLKOUT_PIN != CS_N_PIN,
               "The five bus GPIOs must be distinct");
_Static_assert(PIN_RX != PIN_TX && PIN_RX != PIN_PROT && PIN_TX != PIN_PROT,
               "Control GPIOs must be distinct");
_Static_assert(CLKIN_PIN <= 28 && CS_N_PIN <= 28 && DIN_PIN <= 28 &&
               DOUT_PIN <= 28 && CLKOUT_PIN <= 28 &&
               PIN_RX <= 28 && PIN_TX <= 28 && PIN_PROT <= 28,
               "Use exposed Pico GPIOs");
_Static_assert(SERIAL_HZ > 0, "Clock rate must be positive");
_Static_assert(WRITE_CLKOUT_EDGES == 0 || WRITE_CLKOUT_EDGES == FRAME_BITS,
               "Select read-only CLKOUT or CLKOUT for both phases");
/* ====================================================================== */

/* Separate PIO blocks so TX and RX program lengths remain independent. */
static PIO tx_pio = pio0;
static PIO rx_pio = pio1;
static uint tx_sm, rx_sm, tx_offset, rx_offset;
static pio_sm_config tx_config, rx_config;

#define TX_DONE_IRQ 1u
#define TX_PIN_MASK ((1u << CLKIN_PIN) | (1u << CS_N_PIN) | (1u << DIN_PIN))

typedef enum {
    BUS_OK = 0,
    BUS_IDLE_TIMEOUT,
    BUS_FRAME_TIMEOUT,
    BUS_CLOCK_TIMEOUT
} BusResult;

/* SIO has idle values preloaded before transferring mux ownership. */
static void sio_idle(void) {
    gpio_put(CLKIN_PIN, 0);
    gpio_put(DIN_PIN, 0);
    gpio_put(CS_N_PIN, 1);
    gpio_set_function(CS_N_PIN, GPIO_FUNC_SIO);
    gpio_set_function(CLKIN_PIN, GPIO_FUNC_SIO);
    gpio_set_function(DIN_PIN, GPIO_FUNC_SIO);
}

static inline void apply_ctrl_pins(uint8_t pin_mask) {
    gpio_put(PIN_RX,   (pin_mask >> 0) & 1u);
    gpio_put(PIN_TX,   (pin_mask >> 1) & 1u);
    /* Only mode_select owns PIN_PROT. */
}

static void bus_abort_or_idle(void) {
    sio_idle(); /* de-select the target and park CLKIN low */
    pio_sm_set_enabled(tx_pio, tx_sm, false);
    pio_sm_set_enabled(rx_pio, rx_sm, false);
    pio_interrupt_clear(tx_pio, TX_DONE_IRQ);
}

void spi_start(void) {
    const float divider = (float)clock_get_hz(clk_sys) / (8.0f * (float)SERIAL_HZ);
    hard_assert(divider >= 1.0f && divider < 65536.0f);

    /* mode_select already parked CLKIN/DIN low, CS_N high and released inputs. */
    gpio_disable_pulls(DOUT_PIN);
    gpio_pull_down(CLKOUT_PIN);

    gpio_set_slew_rate(CLKIN_PIN, GPIO_SLEW_RATE_FAST);
    gpio_set_slew_rate(DIN_PIN,   GPIO_SLEW_RATE_FAST);
    gpio_set_slew_rate(CS_N_PIN,  GPIO_SLEW_RATE_FAST);
    gpio_set_drive_strength(CLKIN_PIN, GPIO_DRIVE_STRENGTH_8MA);
    gpio_set_drive_strength(DIN_PIN,   GPIO_DRIVE_STRENGTH_8MA);
    gpio_set_drive_strength(CS_N_PIN,  GPIO_DRIVE_STRENGTH_8MA);

    tx_sm = (uint)pio_claim_unused_sm(tx_pio, true);
    rx_sm = (uint)pio_claim_unused_sm(rx_pio, true);
    tx_offset = pio_add_program(tx_pio, &serial_tx_program);
    rx_offset = pio_add_program(rx_pio, &serial_rx_program);

    tx_config = serial_tx_program_get_default_config(tx_offset);
    sm_config_set_sideset_pins(&tx_config, CLKIN_PIN);
    sm_config_set_out_pins(&tx_config, DIN_PIN, 1);
    sm_config_set_set_pins(&tx_config, DIN_PIN, 1);
    sm_config_set_out_shift(&tx_config, false, true, 32); /* shift left, autopull */
    sm_config_set_fifo_join(&tx_config, PIO_FIFO_JOIN_TX);
    sm_config_set_clkdiv(&tx_config, divider);

    rx_config = serial_rx_program_get_default_config(rx_offset);
    sm_config_set_in_pins(&rx_config, DOUT_PIN);
    sm_config_set_in_shift(&rx_config, false, false, 32);  /* shift left, manual push */
    sm_config_set_out_shift(&rx_config, false, false, 32); /* manual count PULL */
    sm_config_set_clkdiv(&rx_config, 1.0f);                /* full clk_sys for sampling */
    pio_gpio_init(rx_pio, DOUT_PIN);
    pio_gpio_init(rx_pio, CLKOUT_PIN);
}

void spi_stop(void) {
    bus_abort_or_idle();
    gpio_set_function(DOUT_PIN, GPIO_FUNC_SIO);
    gpio_set_function(CLKOUT_PIN, GPIO_FUNC_SIO);
    pio_remove_program(tx_pio, &serial_tx_program, tx_offset);
    pio_remove_program(rx_pio, &serial_rx_program, rx_offset);
    pio_sm_unclaim(tx_pio, tx_sm);
    pio_sm_unclaim(rx_pio, rx_sm);
}

static void bus_prepare(const WriteFrame *write) {
    uint32_t words[FIFO_WORDS];
    pack_write(write, words);

    /* Reset both one-shot programs while SIO holds the target deselected. */
    bus_abort_or_idle();
    pio_sm_init(tx_pio, tx_sm, tx_offset, &tx_config);
    pio_sm_init(rx_pio, rx_sm, rx_offset, &rx_config);
    pio_sm_set_consecutive_pindirs(tx_pio, tx_sm, CLKIN_PIN, 2, true);
    pio_sm_set_consecutive_pindirs(tx_pio, tx_sm, DIN_PIN, 1, true);
    pio_sm_set_consecutive_pindirs(rx_pio, rx_sm, DOUT_PIN, 2, false);
    pio_sm_set_pins_with_mask(tx_pio, tx_sm, 1u << CS_N_PIN, TX_PIN_MASK);
    /* Explicit side-set idle state before ownership moves from SIO to PIO. */
    pio_sm_exec(tx_pio, tx_sm, pio_encode_nop() | pio_encode_sideset(2, 2));
    pio_gpio_init(tx_pio, DIN_PIN);
    pio_gpio_init(tx_pio, CLKIN_PIN);
    pio_gpio_init(tx_pio, CS_N_PIN);

    /* Every word is preloaded. PIO never pauses mid-frame for USB/CPU. */
    pio_sm_put(tx_pio, tx_sm, FRAME_BITS - 1u);
    for (size_t i = 0; i < FIFO_WORDS; ++i) {
        pio_sm_put(tx_pio, tx_sm, words[i]);
    }
    pio_sm_put(rx_pio, rx_sm, WRITE_CLKOUT_EDGES);
}

static BusResult bus_exchange(const WriteFrame *write, ReadFrame *read) {
    const uint64_t timeout_us = READ_TIMEOUT_MARGIN_US +
        (200ull * 1000000ull + SERIAL_HZ - 1u) / SERIAL_HZ;
    uint64_t deadline = time_us_64() + timeout_us;
    uint32_t words[FIFO_WORDS] = {0};
    size_t count = 0;

    /* External CLKOUT must be idle low before starting a transaction. */
    while (gpio_get(CLKOUT_PIN)) {
        if (time_us_64() >= deadline) {
            bus_abort_or_idle();
            return BUS_IDLE_TIMEOUT;
        }
        tight_loop_contents();
    }

    bus_prepare(write);
    deadline = time_us_64() + timeout_us;
    pio_sm_set_enabled(rx_pio, rx_sm, true); /* arm BEFORE transmitting */
    pio_sm_set_enabled(tx_pio, tx_sm, true);

    /* TX PIO generates both write and read phases with a T-long CS_N gap. */
    while (count < FIFO_WORDS || !pio_interrupt_get(tx_pio, TX_DONE_IRQ)) {
        if (count < FIFO_WORDS && !pio_sm_is_rx_fifo_empty(rx_pio, rx_sm)) {
            words[count++] = pio_sm_get(rx_pio, rx_sm);
        }
        if (time_us_64() >= deadline) {
            bus_abort_or_idle();
            return BUS_FRAME_TIMEOUT;
        }
        tight_loop_contents();
    }

    /* Final CLKOUT may fall after CS_N rises because CLKOUT is delayed. */
    while (gpio_get(CLKOUT_PIN)) {
        if (time_us_64() >= deadline) {
            bus_abort_or_idle();
            return BUS_CLOCK_TIMEOUT;
        }
        tight_loop_contents();
    }

    bus_abort_or_idle();
    unpack_read(words, read);
    return BUS_OK;
}

static uint8_t bus_result_to_status(BusResult r) {
    switch (r) {
        case BUS_OK:            return PROTO_STATUS_OK;
        case BUS_IDLE_TIMEOUT:  return PROTO_STATUS_BUS_IDLE_TIMEOUT;
        case BUS_FRAME_TIMEOUT: return PROTO_STATUS_BUS_FRAME_TIMEOUT;
        case BUS_CLOCK_TIMEOUT: return PROTO_STATUS_BUS_CLOCK_TIMEOUT;
    }
    return PROTO_STATUS_BUS_FRAME_TIMEOUT;
}

static void send_response(uint8_t cmd, uint8_t status, const uint8_t *payload, uint8_t len) {
    uint8_t buf[PROTO_MAX_RESP_BYTES];
    const size_t n = proto_encode_response(buf, cmd, status, payload, len);
    for (size_t i = 0; i < n; ++i) {
        putchar_raw(buf[i]);
    }
    stdio_flush();
}

static void handle_request(const ProtoRequest *req, bool bus_ready) {
    switch (req->cmd) {
        case PROTO_CMD_PING: {
            if (req->len != PROTO_PING_REQ_LEN) {
                send_response(req->cmd, PROTO_STATUS_ERR_BAD_LEN, NULL, 0u);
                return;
            }
            if (!bus_ready) {
                send_response(req->cmd, PROTO_STATUS_ERR_INIT_FAILED, NULL, 0u);
                return;
            }
            uint8_t payload[PROTO_PING_RESP_LEN];
            proto_pack_ping_payload(SERIAL_HZ, (uint8_t)WRITE_CLKOUT_EDGES, payload);
            send_response(req->cmd, PROTO_STATUS_OK, payload, PROTO_PING_RESP_LEN);
            return;
        }

        case PROTO_CMD_XFER: {
            if (req->len != PROTO_XFER_REQ_LEN && req->len != (PROTO_XFER_REQ_LEN + 1u)) {
                send_response(req->cmd, PROTO_STATUS_ERR_BAD_LEN, NULL, 0u);
                return;
            }
            if (!bus_ready) {
                send_response(req->cmd, PROTO_STATUS_ERR_INIT_FAILED, NULL, 0u);
                return;
            }

            if (req->len == (PROTO_XFER_REQ_LEN + 1u)) {
                apply_ctrl_pins(req->payload[PROTO_XFER_REQ_LEN]);
            }

            WriteFrame wf;
            ReadFrame rf;
            memset(&rf, 0, sizeof(rf));
            proto_unpack_write_frame(req->payload, &wf);

            const BusResult res = bus_exchange(&wf, &rf);
            if (res != BUS_OK) {
                send_response(req->cmd, bus_result_to_status(res), NULL, 0u);
                return;
            }

            uint8_t payload[PROTO_XFER_RESP_LEN];
            proto_pack_read_frame(&rf, payload);
            send_response(req->cmd, PROTO_STATUS_OK, payload, PROTO_XFER_RESP_LEN);
            return;
        }

        default:
            send_response(req->cmd, PROTO_STATUS_ERR_BAD_CMD, NULL, 0u);
            return;
    }
}

void spi_receive(ProtoParseResult result, const ProtoRequest *req, bool selected) {
    if (result == PROTO_PARSE_READY) {
        handle_request(req, selected);
    } else if (result == PROTO_PARSE_ERR_CRC) {
        send_response(req->cmd, PROTO_STATUS_ERR_BAD_CRC, NULL, 0u);
    } else if (result == PROTO_PARSE_ERR_LEN) {
        send_response(req->cmd, PROTO_STATUS_ERR_BAD_LEN, NULL, 0u);
    }
}
