%% Shared configuration and register image
clear;
clc;
COM_PORT = "COM3";
BAUD_RATE = 115200;
TIMEOUT_S = 5;

% Edit the field values, CSV directory, rx, tx and prot in bit_init.m.
bit_init;
validateattributes(prot, {'numeric', 'logical'}, {'scalar'}, 'bit_init', 'prot');
validateattributes(rx, {'numeric', 'logical'}, {'scalar'}, 'bit_init', 'rx');
validateattributes(tx, {'numeric', 'logical'}, {'scalar'}, 'bit_init', 'tx');
if ~isreal(prot) || (prot ~= 0 && prot ~= 1) || ...
        ~isreal(rx) || (rx ~= 0 && rx ~= 1) || ~isreal(tx) || (tx ~= 0 && tx ~= 1)
    error('Pico:ControlPins', 'prot, rx and tx must each be 0 or 1.');
end
if ~ValidBits || ~isrow(BitStream) || numel(BitStream) ~= 432 || ...
        any(BitStream ~= '0' & BitStream ~= '1')
    error('Pico:BitStream', 'Check bit_init settings and the 432 CSV bit assignments.');
end

% Normalize to bit 431 first. CSV row 1 is bit 0 of register 0.
if LSB_first
    BitStream = fliplr(BitStream);
end

try
    if prot == 0
        port = COM_PORT;
        spi_program_and_verify;
    else
        % Take each 36-bit word MSB first, starting at the right of BitStream.
        SA = 0;
        RA = 0:11;
        DATA = zeros(1, 12, 'uint64');
        for regIndex = 1:12
            lastBit = 432 - 36 * RA(regIndex);
            DATA(regIndex) = uint64(bin2dec(BitStream(lastBit-35:lastBit)));
        end
        operations = {
            {'WRITE', SA, RA, DATA, true};
            {'TEMP', 0};
        };
        rffe_run_operations;
    end
catch err
    fprintf('PASS[11:0] = %s (0x%03X)\n', dec2bin(PASS, 12), PASS);
    rethrow(err);
end
fprintf('PASS[11:0] = %s (0x%03X)\n', dec2bin(PASS, 12), PASS);
