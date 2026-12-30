% Run from main_programing.m. Prepare all commands before opening the serial port.
% Each row in a batch holds a command and its expected acknowledgement.
PASS = uint16(0);  % Low 12 bits, bit n corresponds to 36-bit register n.
TEMP = [];         % Empty until a valid 7-bit temperature code arrives.

steps = {{'RFFE'}; {'PING'}; {'STATUS'}};
setupCount = numel(steps);
steps = [steps; operations(:)];
batches = cell(size(steps));
for i = 1:numel(steps)
    op = steps{i};
    if ~iscell(op) || isempty(op) || ~(ischar(op{1}) || ...
            (isstring(op{1}) && isscalar(op{1})))
        error('Pico:Operation', 'Invalid operation at row %d.', i - setupCount);
    end
    kind = char(op{1});
    switch kind
        case {'RFFE', 'PING', 'STATUS', 'STROBE'}
            validSize = numel(op) == 1;
        case 'WRITE'
            validSize = numel(op) == 4 || numel(op) == 5;
        case 'READ'
            validSize = numel(op) == 3;
        case 'TEMP'
            validSize = numel(op) == 2;
        otherwise
            error('Pico:Operation', 'Unknown operation: %s', kind);
    end
    if ~validSize
        error('Pico:Arguments', 'Wrong number of arguments for %s.', kind);
    end
    if numel(op) > 1
        validateattributes(op{2}, {'numeric'}, ...
            {'scalar', 'real', 'integer', '>=', 0, '<=', 15}, 'main_programing', 'slave');
    end

    switch kind
        case 'RFFE'
            batches{i} = {sprintf('MODE,RFFE,%d,%d', rx, tx), 'OK,MODE,RFFE'};
        case 'PING'
            batches{i} = {'PING', 'OK,PONG'};
        case 'STATUS'
            batches{i} = {'STATUS', 'OK,STATUS,READY'};
        case 'STROBE'
            batches{i} = {'STROBE', 'OK,STROBE'};
        case 'WRITE'
            validateattributes(op{3}, {'numeric'}, ...
                {'vector', 'nonempty', 'real', 'integer', '>=', 0, '<=', 11}, 'main_programing', 'registers');
            validateattributes(op{4}, {'numeric'}, ...
                {'vector', 'nonempty', 'real', 'integer', '>=', 0, '<=', 2^36-1}, 'main_programing', 'data');
            count = numel(op{3});
            if numel(op{4}) ~= count
                error('Pico:SizeMismatch', 'Provide one value per register.');
            end
            commit = false;
            if numel(op) == 5
                validateattributes(op{5}, {'logical', 'numeric'}, {'scalar'}, 'main_programing', 'commit');
                if ~isreal(op{5}) || (op{5} ~= 0 && op{5} ~= 1)
                    error('Pico:InvalidCommit', 'commit must be true, false, 1 or 0.');
                end
                commit = logical(op{5});
            end
            batch = cell(count + commit, 2);
            for j = 1:count
                addr = sprintf('%u,%u', op{2}, op{3}(j));
                batch{j, 1} = sprintf('WRITE,%s,%09X', addr, uint64(op{4}(j)));
                batch{j, 2} = ['OK,WRITE,' addr];
            end
            if commit
                batch(end, :) = {'STROBE', 'OK,STROBE'};
            end
            batches{i} = batch;
        case {'READ', 'TEMP'}
            ra = 15;
            if strcmp(kind, 'READ')
                ra = op{3};
                validateattributes(ra, {'numeric'}, ...
                    {'scalar', 'real', 'integer', '>=', 0, '<=', 15}, 'main_programing', 'register');
                if ra > 11 && ra < 15
                    error('Pico:ReservedAddress', 'Registers 12 through 14 are reserved.');
                end
            end
            batches{i} = {sprintf('READ,%u,%u', op{2}, ra), ''};
    end
end

results = cell(numel(operations), 1);
failedWrites = 0;
fprintf('Connecting to Pico on %s ...\n', COM_PORT);
picoPort = serialport(COM_PORT, BAUD_RATE, 'Timeout', TIMEOUT_S);
try
    configureTerminator(picoPort, 'LF');
    pause(0.2);
    flush(picoPort);
    for i = 1:numel(steps)
        op = steps{i};
        kind = char(op{1});
        batch = batches{i};
        writesCompleted = 0;
        strobeExecuted = false;
        for j = 1:size(batch, 1)
            cmd = batch{j, 1};
            expected = batch{j, 2};
            % Never commit a partial register image.
            if strcmp(cmd, 'STROBE') && failedWrites > 0
                fprintf('STROBE skipped due to failed writes.\n');
                continue;
            end
            writeline(picoPort, cmd);
            raw = readline(picoPort);
            if isempty(raw) || (isstring(raw) && ismissing(raw)) || isempty(strtrim(char(raw)))
                error('Pico:NoResponse', 'No response to %s on %s.', cmd, COM_PORT);
            end
            reply = strtrim(char(raw));
            if startsWith(cmd, 'WRITE,')
                % A complete device error leaves USB framing intact. Try the
                % remaining registers, but abort on lost or mismatched replies.
                bitIndex = double(op{3}(j)) + 1;
                if startsWith(reply, 'ERR,')
                    PASS = bitset(PASS, bitIndex, 0);
                    failedWrites = failedWrites + 1;
                    fprintf(2, '%s returned %s.\n', cmd, reply);
                    continue;
                end
            end
            if startsWith(reply, 'ERR')
                error('Pico:DeviceError', '%s returned %s.', cmd, reply);
            end
            if ~isempty(expected) && ~strcmp(reply, expected)
                error('Pico:UnexpectedResponse', 'Expected %s, received %s.', expected, reply);
            end
            if startsWith(cmd, 'WRITE,')
                PASS = bitset(PASS, bitIndex, 1);
                writesCompleted = writesCompleted + 1;
            elseif strcmp(cmd, 'STROBE')
                strobeExecuted = true;
            end
        end

        switch kind
            case 'RFFE'
                entry = true;
            case 'PING'
                fprintf('Pico connection successful.\n');
                entry = true;
            case 'STATUS'
                status.State = 'READY';
                fprintf('Pico status: %s\n', status.State);
                entry = status;
            case 'WRITE'
                result = struct('SlaveAddress', uint8(op{2}), ...
                    'RegisterAddresses', uint8(op{3}(:)), 'Data36', uint64(op{4}(:)), ...
                    'WritesCompleted', writesCompleted, 'StrobeExecuted', strobeExecuted, ...
                    'Success', writesCompleted == numel(op{3}) && ...
                        (~strcmp(batch{end, 1}, 'STROBE') || strobeExecuted));
                fprintf('Writes completed: %u, STROBE: %d\n', result.WritesCompleted, result.StrobeExecuted);
                entry = result;
            case 'STROBE'
                if strobeExecuted
                    fprintf('STROBE completed.\n');
                end
                entry = strobeExecuted;
            case {'READ', 'TEMP'}
                % Match both echoed addresses, nine data digits, DV and one checksum digit.
                fields = regexp(reply, ['^OK,' cmd ',([0-9A-Fa-f]{9}),([01]),([0-9A-Fa-f])$'], ...
                    'tokens', 'once');
                if isempty(fields)
                    error('Pico:InvalidRead', 'Unexpected response to %s: %s', cmd, reply);
                end
                if strcmp(fields{2}, '0')
                    error('Pico:DataNotValid', 'DV=0 for %s.', cmd);
                end
                value = uint64(hex2dec(fields{1}));
                info = struct('SlaveAddress', uint8(op{2}), 'RegisterAddress', uint8(15), ...
                    'DataValid', true, 'Checksum', uint8(hex2dec(fields{3})));
                if strcmp(kind, 'TEMP')
                    if value > 127
                        error('Pico:Temperature', 'Expected a 7-bit temperature code.');
                    end
                    TEMP = uint8(value);
                    temperatureCode = TEMP;
                    tempInfo = info;
                    fprintf('Raw temperature code: %u\n', temperatureCode);
                else
                    info.RegisterAddress = uint8(op{3});
                    data36 = value;
                    readInfo = info;
                    fprintf('Read data: 0x%09X\n', data36);
                end
                entry = info;
                entry.Data36 = value;
        end
        if i > setupCount
            results{i - setupCount} = entry;
        end
    end
    if failedWrites > 0
        error('Pico:WriteFailed', '%d register write(s) failed.', failedWrites);
    end
catch err
    clear picoPort;
    rethrow(err);
end
clear picoPort;

% Scripts share the base workspace. Keep only the settings, plan and outputs.
clear steps setupCount batches i j op kind validSize count commit batch addr ra;
clear cmd expected raw reply entry fields value info;
clear bitIndex failedWrites writesCompleted strobeExecuted;
