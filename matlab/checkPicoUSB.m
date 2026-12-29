% Set the COM port, then run this script to inspect raw USB replies.
% Only PING and STATUS are sent. No register access is performed.
COM_PORT = "COM3";
commands = {'PING', 'STATUS'};
expected = {'OK,PONG', 'OK,STATUS,READY'};
usbPassed = false;
usbPort = serialport(COM_PORT, 115200, 'Timeout', 3);
try
    configureTerminator(usbPort, 'LF');
    pause(0.5);
    flush(usbPort);
    for k = 1:numel(commands)
        writeline(usbPort, commands{k});
        bytes = uint8([]);
        startTime = tic;
        while toc(startTime) < 3
            n = usbPort.NumBytesAvailable;
            if n > 0
                chunk = read(usbPort, n, 'uint8');
                bytes = [bytes reshape(uint8(chunk), 1, [])]; %#ok<AGROW>
                if any(bytes == 10)
                    break
                end
            end
            pause(0.01);
        end
        fprintf('%s -> %d bytes: ', commands{k}, numel(bytes));
        fprintf('%02X ', bytes);
        fprintf('\n');
        if isempty(bytes)
            fprintf('No bytes received. Check COM port and firmware.\n');
            break
        end
        if ~any(bytes == 10)
            fprintf('Bytes received without LF.\n');
            break
        end
        if ~strcmp(strtrim(char(bytes)), expected{k})
            fprintf('Unexpected response. Expected %s.\n', expected{k});
            break
        end
        fprintf('%s\n', expected{k});
        usbPassed = (k == numel(commands));
    end
catch err
    clear usbPort;
    rethrow(err);
end
clear usbPort;
if usbPassed
    fprintf('Pico USB check passed.\n');
end
