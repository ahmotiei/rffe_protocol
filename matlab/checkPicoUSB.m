function checkPicoUSB(port)
% Call checkPicoUSB("COM3") after confirming the Pico's COM number.
% Only PING and STATUS are sent. No register access is performed.
    s = serialport(port, 115200, "Timeout", 3);
    configureTerminator(s, "LF");
    pause(0.5);
    flush(s);
    commands = ["PING", "STATUS"];
    expected = ["OK,PONG", "OK,STATUS,READY"];
    for k = 1:2
        writeline(s, commands(k));
        bytes = uint8([]);
        start = tic;
        while toc(start) < 3
            n = s.NumBytesAvailable;
            if n > 0
                chunk = read(s, n, "uint8");
                bytes = [bytes reshape(uint8(chunk), 1, [])]; %#ok<AGROW>
                if any(bytes == 10)
                    break
                end
            end
            pause(0.01);
        end
        fprintf('%s -> %d bytes: ', char(commands(k)), numel(bytes));
        fprintf('%02X ', bytes);
        fprintf('\n');
        if isempty(bytes)
            fprintf('No bytes received. Check COM port and firmware.\n');
            return
        end
        if ~any(bytes == 10)
            fprintf('Bytes received without LF.\n');
            return
        end
        if ~strcmp(strtrim(char(bytes)), char(expected(k)))
            fprintf('Unexpected response. Expected %s.\n', char(expected(k)));
            return
        end
        fprintf('%s\n', char(expected(k)));
    end
    fprintf('Pico USB check passed.\n');
end
