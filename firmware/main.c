#include "mode.h"
#include "spi/bridge.h"
#include "commands.h"
#include "pico/stdlib.h"
#include "pico/stdio_usb.h"

int main(void) {
    mode_init();
    stdio_init_all();
    command_input_t input = {0};
    char reply[REPLY_SIZE];
    while (true) {
        if (!stdio_usb_connected()) {
            input = (command_input_t){0};
            sleep_ms(5);
            continue;
        }
        int byte = getchar_timeout_us(PROTO_BYTE_TIMEOUT_US);
        if (byte < 0) {
            input = (command_input_t){0};
        } else if (command_feed(&input, byte, reply)) {
            stdio_puts_raw(reply);
        }
    }
}
