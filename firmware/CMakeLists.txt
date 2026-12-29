cmake_minimum_required(VERSION 3.17)
if(NOT PICO_SDK_PATH)
    set(PICO_SDK_PATH "$ENV{PICO_SDK_PATH}")
endif()
include("${PICO_SDK_PATH}/external/pico_sdk_import.cmake")
project(rffe_pico C CXX ASM)
set(CMAKE_C_STANDARD 11)
pico_sdk_init()

set(RFFE_SCLK 10 CACHE STRING "Pico SCLK GPIO")
set(RFFE_SDATA 11 CACHE STRING "Pico bidirectional SDATA GPIO")

add_executable(rffe_pico main.c commands.c rffe.c bus.c mode.c spi/bridge.c)
pico_generate_pio_header(rffe_pico ${CMAKE_CURRENT_LIST_DIR}/spi/custom_serial.pio)
pico_generate_pio_header(rffe_pico ${CMAKE_CURRENT_LIST_DIR}/rffe.pio)
target_compile_definitions(rffe_pico PRIVATE
    RFFE_SCLK=${RFFE_SCLK} RFFE_SDATA=${RFFE_SDATA}
    PICO_STDIO_DEFAULT_CRLF=0 PICO_STDIO_USB_CONNECTION_WITHOUT_DTR=1)
target_link_libraries(rffe_pico PRIVATE pico_stdlib hardware_pio hardware_clocks)
pico_enable_stdio_uart(rffe_pico 0)
pico_enable_stdio_usb(rffe_pico 1)
pico_add_extra_outputs(rffe_pico)
