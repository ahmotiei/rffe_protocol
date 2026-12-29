classdef PicoController < handle
    % PicoController
    % MATLAB interface for controlling a Raspberry Pi Pico over USB CDC
    % (virtual COM port).
    %
    % Host-to-Pico ASCII protocol (LF terminated):
    %   PING
    %       -> OK,PONG
    %   STATUS
    %       -> OK,STATUS,READY
    %   WRITE,<SA>,<RA>,<DATA_HEX_9>
    %       -> OK,WRITE,<SA>,<RA>
    %   STROBE
    %       -> OK,STROBE
    %   READ,<SA>,<RA>
    %       -> OK,READ,<SA>,<RA>,<DATA_HEX_9>,<DV>,<CS_HEX>
    %
    % DATA_HEX_9 is exactly 9 hexadecimal digits (36 bits).
    % This is the MATLAB-side interface contract. The Pico firmware must
    % implement the same commands and response formats.

    properties (SetAccess = private)
        PortName
        BaudRate
        Timeout
    end

    properties (Access = private)
        SerialObj = []
    end

    methods
        function obj = PicoController(portName, baudRate, timeout)
            % Constructor.
            % Example:
            %   pico = PicoController("COM5", 115200, 5);

            if nargin < 1 || isempty(portName)
                error('PicoController:MissingPort', ...
                    'Specify the Pico COM port, for example "COM5".');
            end

            if nargin < 2 || isempty(baudRate)
                baudRate = 115200;
            end

            if nargin < 3 || isempty(timeout)
                timeout = 5;
            end

            if ~(ischar(portName) || (isstring(portName) && isscalar(portName)))
                error('PicoController:InvalidPort', ...
                    'portName must be a character vector or string scalar.');
            end

            validateattributes(baudRate, {'numeric'}, ...
                {'scalar', 'real', 'finite', 'integer', 'positive'});
            validateattributes(timeout, {'numeric'}, ...
                {'scalar', 'real', 'finite', 'positive'});

            obj.PortName = string(portName);
            obj.BaudRate = double(baudRate);
            obj.Timeout = double(timeout);
        end

        function connected = connect(obj)
            % Open the USB serial connection and verify it with PING.

            if ~isempty(obj.SerialObj)
                connected = obj.ping();
                return;
            end

            try
                obj.SerialObj = serialport( ...
                    char(obj.PortName), obj.BaudRate, ...
                    "Timeout", obj.Timeout);

                configureTerminator(obj.SerialObj, "LF");
                flush(obj.SerialObj);
                pause(0.2);

                connected = obj.ping();
            catch ME
                obj.SerialObj = [];
                throwAsCaller(ME);
            end
        end

        function disconnect(obj)
            % Close the serial connection.

            if ~isempty(obj.SerialObj)
                try
                    flush(obj.SerialObj);
                catch
                    % Ignore errors while closing an already unavailable port.
                end
                obj.SerialObj = [];
            end
        end

        function delete(obj)
            % Release the serial port when the controller object is deleted.
            obj.disconnect();
        end

        function ok = ping(obj)
            % Check whether the Pico responds.

            response = obj.sendCommand("PING");
            obj.requireExactResponse(response, "OK,PONG", "PING");
            ok = true;
        end

        function status = getStatus(obj)
            % Read the Pico status.
            % Expected response: OK,STATUS,<state>

            response = obj.sendCommand("STATUS");
            fields = split(string(response), ",");

            if numel(fields) < 3 || fields(1) ~= "OK" || fields(2) ~= "STATUS"
                error('PicoController:UnexpectedResponse', ...
                    'Unexpected STATUS response: %s', char(response));
            end

            status = struct();
            status.State = join(fields(3:end), ",");
        end

        function report = writeRegister(obj, slaveAddress, registerAddress, data36, commit)
            % Write one 36-bit value to one Shadow Register.
            %
            % commit = false: leave the new value in Shadow; do not STROBE.
            % commit = true : issue STROBE after the successful WRITE.
            %
            % Example:
            %   pico.writeRegister(0, 2, uint64(hex2dec('123456789')), false);

            if nargin < 5 || isempty(commit)
                commit = false;
            end

            report = obj.writeRegisters( ...
                slaveAddress, registerAddress, data36, commit);
        end

        function report = writeRegisters(obj, slaveAddress, registerAddresses, dataValues, commit)
            % Write multiple 36-bit values to Shadow Registers.
            %
            % registerAddresses and dataValues must have the same number
            % of elements. Writes are sent in the supplied order.
            %
            % commit = false: do not issue STROBE.
            % commit = true : issue exactly one STROBE after all WRITEs succeed.
            %
            % If any WRITE fails, this method throws an error and does not
            % issue STROBE. Earlier successful writes may still remain in
            % the device's Shadow Registers.
            %
            % Example:
            %   ras = [0 1 2];
            %   vals = uint64([hex2dec('000000001'), ...
            %                  hex2dec('000000002'), ...
            %                  hex2dec('000000003')]);
            %   pico.writeRegisters(0, ras, vals, true);

            obj.assertConnected();

            if nargin < 5 || isempty(commit)
                commit = false;
            end

            slaveAddress = obj.validateSlaveAddress(slaveAddress);
            registerAddresses = obj.validateWritableAddresses(registerAddresses);
            dataValues = obj.validateData36Vector(dataValues);

            if numel(registerAddresses) ~= numel(dataValues)
                error('PicoController:SizeMismatch', ...
                    'registerAddresses and dataValues must have the same number of elements.');
            end

            commit = obj.validateCommitFlag(commit);

            for k = 1:numel(registerAddresses)
                dataHex = sprintf('%09X', dataValues(k));
                command = sprintf('WRITE,%u,%u,%s', ...
                    slaveAddress, registerAddresses(k), dataHex);

                response = obj.sendCommand(string(command));

                expected = sprintf('OK,WRITE,%u,%u', ...
                    slaveAddress, registerAddresses(k));

                obj.requireExactResponse(response, string(expected), "WRITE");
            end

            strobeExecuted = false;
            if commit
                obj.strobe();
                strobeExecuted = true;
            end

            report = struct();
            report.SlaveAddress = uint8(slaveAddress);
            report.RegisterAddresses = uint8(registerAddresses(:));
            report.Data36 = dataValues(:);
            report.WritesCompleted = numel(registerAddresses);
            report.StrobeExecuted = strobeExecuted;
            report.Success = true;
        end

        function ok = strobe(obj)
            % Commit Shadow Register values to Main Registers.
            % The RFFE specification describes STROBE as a separate
            % transaction with BC=1; no slave/register address is sent here.

            response = obj.sendCommand("STROBE");
            obj.requireExactResponse(response, "OK,STROBE", "STROBE");
            ok = true;
        end

        function [data36, info] = readRegister(obj, slaveAddress, registerAddress)
            % Read one 36-bit Main Register.
            % Writable register addresses are 0..11; address 15 is the
            % read-only temperature register. Addresses 12..14 are reserved.
            %
            % Expected response:
            %   OK,READ,<SA>,<RA>,<DATA_HEX_9>,<DV>,<CS_HEX>

            obj.assertConnected();

            slaveAddress = obj.validateSlaveAddress(slaveAddress);
            registerAddress = obj.validateReadableAddress(registerAddress);

            command = sprintf('READ,%u,%u', slaveAddress, registerAddress);
            response = obj.sendCommand(string(command));
            fields = split(string(response), ",");

            if numel(fields) ~= 7 || fields(1) ~= "OK" || fields(2) ~= "READ"
                error('PicoController:UnexpectedResponse', ...
                    'Unexpected READ response: %s', char(response));
            end

            saEcho = str2double(fields(3));
            raEcho = str2double(fields(4));

            if isnan(saEcho) || isnan(raEcho) || ...
                    saEcho ~= slaveAddress || raEcho ~= registerAddress
                error('PicoController:AddressMismatch', ...
                    'READ response address does not match the request: %s', char(response));
            end

            dataHex = char(fields(5));
            if numel(dataHex) ~= 9 || ...
                    any(~ismember(upper(dataHex), '0123456789ABCDEF'))
                error('PicoController:InvalidDataField', ...
                    'READ response must contain exactly 9 hexadecimal data digits.');
            end

            dv = str2double(fields(6));
            checksumHex = char(fields(7));

            if isnan(dv) || ~ismember(dv, [0 1])
                error('PicoController:InvalidDataValid', ...
                    'The DV field in the READ response must be 0 or 1.');
            end

            if numel(checksumHex) ~= 1 || ...
                    any(~ismember(upper(checksumHex), '0123456789ABCDEF'))
                error('PicoController:InvalidChecksumField', ...
                    'The CS field must be one hexadecimal digit.');
            end

            if dv ~= 1
                error('PicoController:DataNotValid', ...
                    'The Pico reported DV=0 for READ from SA=%d, RA=%d.', ...
                    slaveAddress, registerAddress);
            end

            % A 9-digit hexadecimal value is at most 36 bits and is exactly
            % representable as a MATLAB double before conversion to uint64.
            data36 = uint64(hex2dec(dataHex));

            info = struct();
            info.SlaveAddress = uint8(slaveAddress);
            info.RegisterAddress = uint8(registerAddress);
            info.DataValid = logical(dv);
            info.Checksum = uint8(hex2dec(checksumHex));
        end

        function [temperatureCode, info] = readTemperature(obj, slaveAddress)
            % Read the read-only temperature register at address 15.
            % The PDF specifies 29 leading zeros and a 7-bit temperature
            % code in the LSBs. No physical-unit conversion is applied here.

            if nargin < 2 || isempty(slaveAddress)
                slaveAddress = 0;
            end

            [data36, info] = obj.readRegister(slaveAddress, 15);

            if bitshift(data36, -7) ~= uint64(0)
                error('PicoController:UnexpectedTemperatureFormat', ...
                    'The upper 29 bits of the temperature register are not zero.');
            end

            temperatureCode = uint8(bitand(data36, uint64(127)));
        end
    end

    methods (Access = private)
        function response = sendCommand(obj, command)
            % Send one LF-terminated command and read one LF-terminated reply.

            obj.assertConnected();

            writeline(obj.SerialObj, char(command));
            raw = readline(obj.SerialObj);
            if isempty(raw)
                error('PicoController:Timeout', ...
                    'No complete LF-terminated reply to %s on %s within %g s.', ...
                    char(command), char(obj.PortName), obj.Timeout);
            end
            response = strtrim(string(raw));
            if ~isscalar(response) || ismissing(response) || strlength(response) == 0
                error('PicoController:EmptyResponse', ...
                    'Empty or invalid reply to %s on %s.', ...
                    char(command), char(obj.PortName));
            end

            if startsWith(response, "ERR", 'IgnoreCase', true)
                error('PicoController:DeviceError', ...
                    'Pico reported an error for "%s": %s', ...
                    char(command), char(response));
            end
        end

        function requireExactResponse(obj, response, expected, commandName)
            if string(response) ~= string(expected)
                error('PicoController:UnexpectedResponse', ...
                    'Unexpected response to %s. Expected "%s", received "%s".', ...
                    char(commandName), char(expected), char(response));
            end
        end

        function assertConnected(obj)
            if isempty(obj.SerialObj)
                error('PicoController:NotConnected', ...
                    'Pico is not connected. Call pico.connect() first.');
            end
        end

        function value = validateSlaveAddress(obj, value)
            %#ok<INUSD>
            value = obj.validateIntegerScalar(value, 0, 15, 'slaveAddress');
        end

        function value = validateWritableAddresses(obj, values)
            %#ok<INUSD>
            if ~isnumeric(values) || ~isreal(values) || isempty(values) || ~isvector(values)
                error('PicoController:InvalidRegisterAddresses', ...
                    'registerAddresses must be a nonempty numeric vector.');
            end

            values = double(values(:));
            if any(isnan(values)) || any(isinf(values)) || ...
                    any(values ~= fix(values)) || any(values < 0) || any(values > 11)
                error('PicoController:InvalidRegisterAddresses', ...
                    'Writable register addresses must be integers from 0 through 11.');
            end

            value = values;
        end

        function value = validateReadableAddress(obj, value)
            %#ok<INUSD>
            value = obj.validateIntegerScalar(value, 0, 15, 'registerAddress');

            if ~ismember(value, [0:11 15])
                error('PicoController:ReservedRegisterAddress', ...
                    'Readable addresses are 0..11 and 15. Addresses 12..14 are reserved.');
            end
        end

        function values = validateData36Vector(obj, values)
            %#ok<INUSD>
            if ~isnumeric(values) || ~isreal(values) || isempty(values) || ~isvector(values)
                error('PicoController:InvalidData', ...
                    'dataValues must be a nonempty numeric vector.');
            end

            valuesDouble = double(values(:));
            max36 = double(2^36 - 1);

            if any(isnan(valuesDouble)) || any(isinf(valuesDouble)) || ...
                    any(valuesDouble ~= fix(valuesDouble)) || ...
                    any(valuesDouble < 0) || any(valuesDouble > max36)
                error('PicoController:DataOutOfRange', ...
                    'Every register value must be an integer in the range 0..2^36-1.');
            end

            values = uint64(values(:));
        end

        function value = validateIntegerScalar(obj, value, minimum, maximum, name)
            %#ok<INUSD>
            if ~isnumeric(value) || ~isreal(value) || ~isscalar(value)
                error('PicoController:InvalidArgument', ...
                    '%s must be a numeric scalar.', name);
            end

            valueDouble = double(value);
            if isnan(valueDouble) || isinf(valueDouble) || ...
                    valueDouble ~= fix(valueDouble) || ...
                    valueDouble < minimum || valueDouble > maximum
                error('PicoController:ArgumentOutOfRange', ...
                    '%s must be an integer from %d through %d.', ...
                    name, minimum, maximum);
            end

            value = valueDouble;
        end

        function value = validateCommitFlag(obj, value)
            %#ok<INUSD>
            if ~(islogical(value) || isnumeric(value)) || ...
                    ~isscalar(value) || ~isreal(value)
                error('PicoController:InvalidCommitFlag', ...
                    'commit must be true/false or numeric 1/0.');
            end

            valueDouble = double(value);
            if isnan(valueDouble) || isinf(valueDouble) || ...
                    ~ismember(valueDouble, [0 1])
                error('PicoController:InvalidCommitFlag', ...
                    'commit must be true/false or numeric 1/0.');
            end

            value = logical(valueDouble);
        end
    end
end
