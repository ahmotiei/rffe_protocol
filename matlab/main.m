%% Pico connection
clear;
clc;
PROT = 1;  % GP12: 0 = SPI, 1 = RFFE
COM_PORT = "COM3";
BAUD_RATE = 115200;
TIMEOUT_S = 5;

validateattributes(PROT, {'numeric', 'logical'}, {'scalar'}, 'main', 'PROT');
if ~isreal(PROT) || (PROT ~= 0 && PROT ~= 1)
    error('Pico:Protocol', 'PROT must be 0 (SPI) or 1 (RFFE).');
end
if PROT
    PROTOCOL = "RFFE";
else
    PROTOCOL = "SPI";
end

%% Shared control outputs for both RFFE and SPI
rx = 0;  % GP7
tx = 1;  % GP8
validateattributes(rx, {'numeric', 'logical'}, {'scalar'}, 'main', 'rx');
validateattributes(tx, {'numeric', 'logical'}, {'scalar'}, 'main', 'tx');
if ~isreal(rx) || ~isreal(tx) || (rx ~= 0 && rx ~= 1) || (tx ~= 0 && tx ~= 1)
    error('Pico:ControlPins', 'rx and tx must each be 0 or 1.');
end

%% SPI: run the existing 6 x 72-bit programmer.
if strcmpi(PROTOCOL, "SPI")
    % Leave empty to generate BitStream from bits_desc.csv and bits_map.csv.
    % Alternatively provide all 432 bits here as a binary character vector.
    SPI_BITS = '';
    if isempty(SPI_BITS)
        spi_build_bitstream;
    else
        BitStream = SPI_BITS;
    end
    prot = PROT;  % Keep the original SPI packet format.
    port = COM_PORT;
    spi_program_and_verify;
    return;
end

%% RFFE: uncomment the desired operations, then run this entire script.
% The order below is the execution order. With no rows, only mode selection, PING and STATUS run.
% WRITE: slave, register(s), 36-bit value(s), send one STROBE after all writes.
% READ:  slave, register. TEMP: slave (reads register 15).
% STROBE transfers all Shadow registers to Main across the bus.
% Optional four-register example. Enable the matching WRITE row below.
SA = 0;
RA = [0 1 2 3];
DATA = [hex2dec('123456789'), hex2dec('AAAAAAAAA'), ...
        hex2dec('BBBBBBBBB'), hex2dec('FFFFFFFFF')];
operations = {
    % {'WRITE', 0, 2, hex2dec('123456789'), false};
    % {'WRITE', 0, 2, hex2dec('123456789'), true};
    % {'WRITE', 0, [0 1 2], [1 2 3], false};
    % {'WRITE', 0, [0 1 2], [1 2 3], true};
    % {'WRITE', SA, RA, DATA, true};
    % {'STROBE'};
    % {'READ', 0, 2};
    % {'TEMP', 0};
};

%% Run the plan and leave one entry per operation in results.
rffe_run_operations;
