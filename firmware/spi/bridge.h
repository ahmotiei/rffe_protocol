#pragma once

#include "protocol.h"

#define CLKIN_PIN  2u  // shared_pad[1] / AD1
#define CS_N_PIN   3u  // shared_pad[0] / AD0
#define DIN_PIN    4u  // shared_pad[4]
#define DOUT_PIN   5u  // shared_pad[2] / AD2
#define CLKOUT_PIN 6u  // shared_pad[3] / AD3
#define PIN_RX     7u
#define PIN_TX     8u
#define PIN_PROT  12u

#define PROTO_BYTE_TIMEOUT_US 50000u

void spi_start(void);
void spi_stop(void);
void spi_receive(ProtoParseResult result, const ProtoRequest *req, bool selected);
