% Program 6 registers (addresses 1..6) via Raspberry Pi Pico from Windows MATLAB,
% driving RX/TX/prot output pins, reading back each 88-bit response, and
% verifying header and 72-bit data.
%
% Pure script version (no local functions).
%
% Required workspace variables (define in your calling script before running):
%   BitStream - 432-bit binary char/string (6 x 72-bit chunks, MSB first)
%               bit_init places bits 431:360 first (address 6) and 71:0 last (address 1).
%   rx        - RX pin state (0/1 or logical)
%   tx        - TX pin state (0/1 or logical)
%   prot      - must be 0 for SPI. Firmware controls the protocol pin.
%
% main_programing.m specifies a fixed port. Standalone fallback order:
%   1. Existing workspace variable `port` (if non-empty)
%   2. Cached port saved from a previous run (`getpref("pico_bridge", "last_port")`)
%   3. Auto-scan `serialportlist("available")` via PING (saves result for next run)

%% ==================== 1. VALIDATE WORKSPACE INPUTS ====================
PASS = uint16(0);  % Low 12 bits, bit n corresponds to 36-bit register n.
TEMP = [];         % Empty until a valid 7-bit temperature code arrives.

required_vars = ["BitStream", "rx", "tx", "prot"];
for v_idx = 1:numel(required_vars)
    if ~exist(required_vars(v_idx), "var")
        error("spi_program_and_verify:MissingInput", ...
              "Workspace variable '%s' must be defined before running spi_program_and_verify.", ...
              required_vars(v_idx));
    end
end

%% ==================== 2. PARSE 432-BIT BITSTREAM & PINS ====================
if ~(ischar(BitStream) || isstring(BitStream))
    error("spi_program_and_verify:InvalidBitStreamType", "BitStream must be a char vector or string.");
end
bs_str = replace(strip(string(BitStream)), ["_", " "], "");
if strlength(bs_str) ~= 432
    error("spi_program_and_verify:InvalidBitStreamLength", ...
          "BitStream must be exactly 432 bits (6 x 72; got %d).", strlength(bs_str));
end
bs_char = char(bs_str);
if any(bs_char ~= '0' & bs_char ~= '1')
    error("spi_program_and_verify:InvalidBitStreamChars", "BitStream must contain only '0' and '1'.");
end

NUM_REGS = 6;
chunks = zeros(NUM_REGS, 9, "uint8");
for r_idx = 1:NUM_REGS
    bit_offset = (r_idx - 1) * 72;
    for b_idx = 1:9
        chunks(r_idx, b_idx) = uint8(bin2dec(bs_char(bit_offset + (b_idx - 1) * 8 + (1:8))));
    end
end

pin_mask = bitor( ...
    bitor(uint8(logical(rx)), bitshift(uint8(logical(tx)), 1)), ...
    bitshift(uint8(logical(prot)), 2));
pin_mask = bitand(pin_mask, uint8(0x07));

ALL_BITS_MASK = uint8(repmat(0xFF, 1, 9));

regs = repmat(struct( ...
    "name",            "", ...
    "header",          uint8(0), ...
    "data",            zeros(1, 9, "uint8"), ...
    "reserved",        uint8(0), ...
    "RX",              logical(rx), ...
    "TX",              logical(tx), ...
    "check_header",    true, ...
    "expected_header", uint8(0), ...
    "data_mask",       ALL_BITS_MASK, ...
    "check_r",         false, ...
    "expected_r",      uint8(0)), 1, NUM_REGS);

for k = 1:NUM_REGS
    addr = uint8(NUM_REGS - k + 1);
    regs(k).name            = sprintf("REG_0x%02X", addr);
    regs(k).header          = addr;
    regs(k).data            = chunks(k, :);
    regs(k).expected_header = addr;
end

%% ==================== 3. RESOLVE, OPEN & PING COM PORT ====================
PREF_GROUP = "pico_bridge";
PREF_KEY   = "last_port";
CMD_PING   = uint8(0x01);
CMD_XFER   = uint8(0x02);

cached_port = "";
fixed_port = false;
if exist("port", "var") && (isstring(port) || ischar(port)) && strlength(strip(string(port))) > 0
    cached_port = strip(string(port));
    fixed_port = true;
elseif ispref(PREF_GROUP, PREF_KEY)
    saved_port = string(getpref(PREF_GROUP, PREF_KEY));
    if strlength(strip(saved_port)) > 0
        cached_port = strip(saved_port);
    end
end

% Build PING request packet once (SOF + CMD + LEN + CRC8)
ping_body = [CMD_PING, uint8(0)];
crc_val = uint8(0);
for ci = 1:numel(ping_body)
    crc_val = bitxor(crc_val, ping_body(ci));
    for cb = 1:8
        if bitand(crc_val, uint8(0x80)) ~= 0
            crc_val = bitxor(bitshift(crc_val, 1), uint8(0x07));
        else
            crc_val = bitshift(crc_val, 1);
        end
    end
end
ping_req = [uint8(0xAA), uint8(0x55), ping_body, crc_val];

connected = false;
avail_ports = string.empty;

for scan_phase = 1:2
    if connected
        break;
    end

    if scan_phase == 1
        if strlength(cached_port) == 0
            continue;
        end
        ports_to_try  = cached_port;
        probe_timeout = 2.0;
    else
        if strlength(cached_port) > 0
            fprintf("Cached port %s did not respond; scanning available COM ports...\n", cached_port);
        end
        avail_ports = string(serialportlist("available"));
        if isempty(avail_ports)
            error("spi_program_and_verify:NoPorts", "No available COM ports found.");
        end
        fprintf("Available COM ports: %s\n", strjoin(avail_ports, ", "));
        ports_to_try  = avail_ports;
        probe_timeout = 0.5;
    end

    for p_idx = 1:numel(ports_to_try)
        candidate_port = ports_to_try(p_idx);
        clear sp;
        try
            sp = serialport(candidate_port, 115200, "Timeout", probe_timeout);

            % RP2040 TinyUSB CDC requires DTR asserted by Windows usbser.sys
            setDTR(sp, true);
            try
                setRTS(sp, true);
            catch
            end
            pause(0.10);
            flush(sp);

            % Select SPI before switching from LF-delimited text to raw bytes.
            configureTerminator(sp, "LF");
            writeline(sp, sprintf('MODE,SPI,%d,%d', rx, tx));
            mode_reply = readline(sp);
            if ~isequal(strtrim(string(mode_reply)), "OK,MODE,SPI")
                error("spi_program_and_verify:Mode", "SPI mode not acknowledged on %s.", candidate_port);
            end

            % Send PING
            flush(sp, "input");
            write(sp, ping_req, "uint8");

            % Read PING response header (5 bytes: 0x55, 0xAA, cmd, status, len)
            resp_hdr = reshape(uint8(read(sp, 5, "uint8")), 1, []);
            if numel(resp_hdr) < 5
                error("pico_ping:Timeout", "Timed out waiting for PING response header.");
            end
            if resp_hdr(1) ~= uint8(0x55) || resp_hdr(2) ~= uint8(0xAA)
                error("pico_ping:BadSOF", "Invalid PING response SOF.");
            end
            resp_cmd    = resp_hdr(3);
            resp_status = resp_hdr(4);
            resp_len    = double(resp_hdr(5));

            % Read PING payload + CRC
            resp_tail = reshape(uint8(read(sp, resp_len + 1, "uint8")), 1, []);
            if numel(resp_tail) < resp_len + 1
                error("pico_ping:Timeout", "Timed out waiting for PING response payload.");
            end
            resp_payload = reshape(resp_tail(1:resp_len), 1, resp_len);
            rx_crc       = resp_tail(end);

            crc_in  = [resp_hdr(3:5), resp_payload];
            crc_val = uint8(0);
            for ci = 1:numel(crc_in)
                crc_val = bitxor(crc_val, crc_in(ci));
                for cb = 1:8
                    if bitand(crc_val, uint8(0x80)) ~= 0
                        crc_val = bitxor(bitshift(crc_val, 1), uint8(0x07));
                    else
                        crc_val = bitshift(crc_val, 1);
                    end
                end
            end
            if rx_crc ~= crc_val
                error("pico_ping:BadCRC", "PING response CRC mismatch.");
            end
            if resp_status ~= 0 || resp_cmd ~= CMD_PING || numel(resp_payload) ~= 5
                error("pico_ping:BadResponse", "Unexpected PING response.");
            end

            info = struct( ...
                "serial_hz",          double(typecast(resp_payload(1:4), "uint32")), ...
                "write_clkout_edges", double(resp_payload(5)));

            sp.Timeout = 2.0;
            port       = candidate_port;
            connected  = true;
            break;
        catch ME
            if exist("sp", "var")
                delete(sp);
                clear sp;
            end
            if fixed_port
                rethrow(ME);
            end
        end
    end
end

if ~connected
    error("spi_program_and_verify:NotFound", ...
          "No Pico bridge responded to PING on available ports: %s", ...
          strjoin(avail_ports, ", "));
end

if ~fixed_port
    setpref(PREF_GROUP, PREF_KEY, char(port));
end

%% ==================== 4. PROGRAM & VERIFY 6 REGISTERS ====================
passed  = 0;
failed  = 0;
results = cell(1, NUM_REGS);

try
    fprintf("Connected on %s: CLKIN=%d Hz, WRITE_CLKOUT_EDGES=%d\n", ...
            port, info.serial_hz, info.write_clkout_edges);

    for k = 1:NUM_REGS
        reg = regs(k);

        headerByte   = uint8(reg.header);
        dataBytes    = uint8(reshape(reg.data, 1, 9));
        reservedByte = uint8(reg.reserved);

        % Build XFER packet: SOF(2) + CMD(1) + LEN(1) + PAYLOAD(12) + CRC(1)
        payloadTx = [headerByte, dataBytes, reservedByte, pin_mask];
        xfer_body = [CMD_XFER, uint8(numel(payloadTx)), payloadTx];

        crc_val = uint8(0);
        for ci = 1:numel(xfer_body)
            crc_val = bitxor(crc_val, xfer_body(ci));
            for cb = 1:8
                if bitand(crc_val, uint8(0x80)) ~= 0
                    crc_val = bitxor(bitshift(crc_val, 1), uint8(0x07));
                else
                    crc_val = bitshift(crc_val, 1);
                end
            end
        end
        xfer_req = [uint8(0xAA), uint8(0x55), xfer_body, crc_val];

        % Transmit write frame and read back 88-bit response
        flush(sp, "input");
        write(sp, xfer_req, "uint8");

        resp_hdr = reshape(uint8(read(sp, 5, "uint8")), 1, []);
        if numel(resp_hdr) < 5
            error("spi_program_and_verify:Timeout", "Timed out waiting for Pico response header.");
        end
        if resp_hdr(1) ~= uint8(0x55) || resp_hdr(2) ~= uint8(0xAA)
            error("spi_program_and_verify:BadSOF", ...
                  "Invalid response SOF: 0x%02X 0x%02X.", resp_hdr(1), resp_hdr(2));
        end
        resp_cmd    = resp_hdr(3);
        resp_status = resp_hdr(4);
        resp_len    = double(resp_hdr(5));

        resp_tail = reshape(uint8(read(sp, resp_len + 1, "uint8")), 1, []);
        if numel(resp_tail) < resp_len + 1
            error("spi_program_and_verify:Timeout", "Timed out waiting for Pico response payload.");
        end
        resp_payload = reshape(resp_tail(1:resp_len), 1, resp_len);
        rx_crc       = resp_tail(end);

        crc_in  = [resp_hdr(3:5), resp_payload];
        crc_val = uint8(0);
        for ci = 1:numel(crc_in)
            crc_val = bitxor(crc_val, crc_in(ci));
            for cb = 1:8
                if bitand(crc_val, uint8(0x80)) ~= 0
                    crc_val = bitxor(bitshift(crc_val, 1), uint8(0x07));
                else
                    crc_val = bitshift(crc_val, 1);
                end
            end
        end
        if rx_crc ~= crc_val
            error("spi_program_and_verify:BadCRC", ...
                  "Response CRC mismatch (got 0x%02X, expected 0x%02X).", rx_crc, crc_val);
        end

        if resp_status ~= 0
            switch resp_status
                case 0x01, status_msg = "BUS_IDLE_TIMEOUT (CLKOUT did not become idle low)";
                case 0x02, status_msg = "BUS_FRAME_TIMEOUT (missing CLKOUT edges or incomplete frame)";
                case 0x03, status_msg = "BUS_CLOCK_TIMEOUT (final CLKOUT falling edge timed out)";
                case 0x10, status_msg = "ERR_BAD_CRC";
                case 0x11, status_msg = "ERR_BAD_CMD";
                case 0x12, status_msg = "ERR_BAD_LEN";
                case 0x13, status_msg = "ERR_INIT_FAILED (invalid SERIAL_HZ for clk_sys)";
                otherwise, status_msg = "UNKNOWN_STATUS";
            end
            error("spi_program_and_verify:DeviceError", ...
                  "Pico failed with status 0x%02X (%s).", resp_status, status_msg);
        end

        if resp_cmd ~= CMD_XFER || numel(resp_payload) ~= 11
            error("spi_program_and_verify:BadResponse", ...
                  "Unexpected XFER response (cmd=0x%02X, len=%d).", resp_cmd, numel(resp_payload));
        end

        rxHeader = resp_payload(1);
        rxData   = reshape(resp_payload(2:10), 1, 9);
        rxTail   = resp_payload(11);
        rxR      = bitshift(bitand(rxTail, uint8(0x80)), -7);
        rxTemp   = bitand(rxTail, uint8(0x7F));

        resp = struct( ...
            "header",       rxHeader, ...
            "data",         rxData, ...
            "data_hex",     string(sprintf("%02X", rxData)), ...
            "r",            rxR, ...
            "temp",         rxTemp, ...
            "raw_tail",     rxTail, ...
            "tx_header",    headerByte, ...
            "tx_data",      dataBytes, ...
            "tx_reserved",  reservedByte, ...
            "tx_pin_mask",  pin_mask, ...
            "match_header", rxHeader == headerByte, ...
            "match_data",   isequal(rxData, dataBytes));

        % Verify returned header, masked 72-bit data, and optional R bit
        expHeader = uint8(reg.expected_header);
        expData   = dataBytes;
        dataMask  = uint8(reshape(reg.data_mask, 1, 9));
        expR      = uint8(reg.expected_r);

        headerOk = ~reg.check_header || (rxHeader == expHeader);
        dataXor  = bitand(bitxor(expData, rxData), dataMask);
        dataOk   = all(dataXor == 0);
        rOk      = ~reg.check_r || (rxR == expR);

        chk = struct( ...
            "ok",           headerOk && dataOk && rOk, ...
            "header_ok",    headerOk, ...
            "data_ok",      dataOk, ...
            "r_ok",         rOk, ...
            "data_xor",     dataXor, ...
            "data_xor_hex", string(sprintf("%02X", dataXor)), ...
            "exp_header",   expHeader, ...
            "exp_data",     expData, ...
            "data_mask",    dataMask);

        results{k} = struct("name", reg.name, "rx", resp, "check", chk);

        fprintf("\n[%d/%d] %s\n", k, NUM_REGS, reg.name);
        fprintf("  TX HEAD=0x%02X DATA=0x%s RESERVED=0x%02X PINS(RX=%u TX=%u prot=%u)\n", ...
                resp.tx_header, string(sprintf("%02X", resp.tx_data)), resp.tx_reserved, ...
                reg.RX, reg.TX, prot);
        fprintf("  RX HEAD=0x%02X DATA=0x%s R=%u TEMP=%u (raw, not compared)\n", ...
                resp.header, resp.data_hex, resp.r, resp.temp);

        if ~chk.header_ok
            fprintf("  Header mismatch: expected 0x%02X, got 0x%02X\n", ...
                    chk.exp_header, resp.header);
        end
        if ~chk.data_ok
            fprintf("  DATA mismatch (masked XOR): 0x%s\n", chk.data_xor_hex);
        end
        if ~chk.r_ok
            fprintf("  R mismatch: expected %u, got %u\n", reg.expected_r, resp.r);
        end

        % Each verified 72-bit SPI register covers two 36-bit words.
        if headerOk
            TEMP = rxTemp;
        end
        if chk.ok
            PASS = bitor(PASS, bitshift(uint16(3), 2 * (double(headerByte) - 1)));
            passed = passed + 1;
            fprintf("  RESULT: PASS\n");
        else
            failed = failed + 1;
            fprintf("  RESULT: FAIL\n");
        end
    end
catch ME
    if exist("sp", "var")
        delete(sp);
        clear sp;
    end
    rethrow(ME);
end

% Always release the Windows COM port handle immediately.
delete(sp);
clear sp;

fprintf("\nSUMMARY: PASS=%d FAIL=%d TOTAL=%d\n", passed, failed, NUM_REGS);
if failed > 0
    error("spi_program_and_verify:VerificationFailed", ...
          "%d of %d register check(s) failed.", failed, NUM_REGS);
end
