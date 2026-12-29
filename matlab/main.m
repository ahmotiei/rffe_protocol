%% Pico connection
clear;
clc;
COM_PORT = "COM3";
BAUD_RATE = 115200;
TIMEOUT_S = 5;

%% Uncomment the desired operations, then run this entire script.
% The order below is the execution order. With no rows, only PING and STATUS run.
% WRITE: slave, register(s), 36-bit value(s), send one STROBE after all writes.
% READ:  slave, register. TEMP: slave (reads register 15).
% STROBE transfers all Shadow registers to Main across the bus.
operations = {
    % {'WRITE', 0, 2, hex2dec('123456789'), false};
    % {'WRITE', 0, 2, hex2dec('123456789'), true};
    % {'WRITE', 0, [0 1 2], [1 2 3], false};
    % {'WRITE', 0, [0 1 2], [1 2 3], true};
    %SA = 0;

    %RA = [0 1 2 3];
    
    %DATA = [
    %    hex2dec('123456789')
    %    hex2dec('AAAAAAAAA')
    %    hex2dec('BBBBBBBBB')
    %    hex2dec('FFFFFFFFF')
    %];
    
    %operations = {
    %    {'WRITE', SA, RA, DATA, true};
    %};
    % {'STROBE'};
    % {'READ', 0, 2};
    % {'TEMP', 0};
};

%% Run the plan and leave one entry per operation in results.
runPicoCommands;
