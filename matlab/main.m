%% main.m
% Example application for PicoController.
% Edit the COM port and the values below before running.
%
% IMPORTANT:
% The Pico firmware must implement the ASCII command protocol documented
% in PicoController.m. This MATLAB code cannot operate the external device
% until the matching Pico firmware has been written and flashed.

clear;
clc;

%% Connection settings
COM_PORT = "COM5";       % Change this to the Pico's actual COM port.
BAUD_RATE = 115200;
TIMEOUT_S = 5;

%% Create controller and connect
pico = PicoController(COM_PORT, BAUD_RATE, TIMEOUT_S);

% Ensure the serial port is closed even if a later command causes an error.
cleanupObj = onCleanup(@() pico.disconnect());

fprintf("Connecting to Pico on %s ...\n", COM_PORT);
pico.connect();
fprintf("Pico connection successful.\n");

status = pico.getStatus();
fprintf("Pico status: %s\n", char(status.State));

%% Example 1: Write one register, without STROBE
% The value is written to Shadow Register only.
% Main Register remains unchanged.
%
% value36 = uint64(hex2dec('123456789'));
% result = pico.writeRegister(0, 2, value36, false);

%% Example 2: Write one register, then STROBE
% value36 = uint64(hex2dec('123456789'));
% result = pico.writeRegister(0, 2, value36, true);

%% Example 3: Write multiple registers, without STROBE
% registerAddresses = [0 1 2];
% dataValues = uint64([ ...
%     hex2dec('000000001'), ...
%     hex2dec('000000002'), ...
%     hex2dec('000000003')]);
%
% result = pico.writeRegisters(0, registerAddresses, dataValues, false);

%% Example 4: Write multiple registers, then one STROBE
% registerAddresses = [0 1 2];
% dataValues = uint64([ ...
%     hex2dec('000000001'), ...
%     hex2dec('000000002'), ...
%     hex2dec('000000003')]);
%
% result = pico.writeRegisters(0, registerAddresses, dataValues, true);

%% Example 5: Read one register
% [data36, readInfo] = pico.readRegister(0, 2);
% fprintf("Read data: 0x%09X\n", data36);

%% Example 6: Read temperature register (address 15)
% [temperatureCode, tempInfo] = pico.readTemperature(0);
% fprintf("Raw temperature code: %u\n", temperatureCode);

fprintf("Example setup finished. Uncomment an operation to execute it.\n");

% Disconnect explicitly. onCleanup also protects against errors.
pico.disconnect();
clear cleanupObj;
