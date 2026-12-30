PhaseRX_C1=0;
PhaseRX_C2=0;
PhaseRX_C3=0;
PhaseRX_C4=0;
PhaseTX_C1=0;
PhaseTX_C2=0;
PhaseTX_C3=0;
PhaseTX_C4=0;
RXLowGAtt_C1=0;
RGC2_C1=0;
Att4_8_16_RX_C1=0;
RXLowGAtt_C2=0;
RGC2_C2=0;
Att4_8_16_RX_C2=0;
RXLowGAtt_C3=0;
RGC2_C3=0;
Att4_8_16_RX_C3=0;
RXLowGAtt_C4=0;
RGC2_C4=0;
Att4_8_16_RX_C4=0;
RGC3_C1=0;
RGC4_C1=0;
NC1_C1=0;
RGC3_C2=0;
RGC4_C2=0;
NC1_C2=0;
RGC3_C3=0;
RGC4_C3=0;
NC1_C3=0;
RGC3_C4=0;
RGC4_C4=0;
NC1_C4=0;
TGC1_C1=0;
TXLowGAtt_C1=0;
TGC2_C1=0;
Att4_8_16_TX_C1=0;
TGC1_C2=0;
TXLowGAtt_C2=0;
TGC2_C2=0;
Att4_8_16_TX_C2=0;
TGC1_C3=0;
TXLowGAtt_C3=0;
TGC2_C3=0;
Att4_8_16_TX_C3=0;
TGC1_C4=0;
TXLowGAtt_C4=0;
TGC2_C4=0;
Att4_8_16_TX_C4=0;
RVB2_C1=4;
RVB1_C1=4;
NC2_C1=0;
RVB2_C2=4;
RVB1_C2=4;
NC2_C2=0;
RVB2_C3=4;
RVB1_C3=4;
NC2_C3=0;
RVB2_C4=4;
RVB1_C4=4;
NC2_C4=0;
RVB4_C1=6;
RVB3_C1=4;
NC3_C1=0;
RVB4_C2=6;
RVB3_C2=4;
NC3_C2=0;
RVB4_C3=6;
RVB3_C3=4;
NC3_C3=0;
RVB4_C4=6;
RVB3_C4=4;
NC3_C4=0;
RVBC4_C1=1;
RVBC3_C1=1;
RVBC2_C1=1;
RVBC1_C1=1;
NC4_C1=0;
RVBC4_C2=1;
RVBC3_C2=1;
RVBC2_C2=1;
RVBC1_C2=1;
NC4_C2=0;
RVBC4_C3=1;
RVBC3_C3=1;
RVBC2_C3=1;
RVBC1_C3=1;
NC4_C3=0;
RVBC4_C4=1;
RVBC3_C4=1;
RVBC2_C4=1;
RVBC1_C4=1;
NC4_C4=0;
TVB2_C1=5;
TVB1_C1=5;
NC5_C1=0;
TVB2_C2=5;
TVB1_C2=5;
NC5_C2=0;
TVB2_C3=5;
TVB1_C3=5;
NC5_C3=0;
TVB2_C4=5;
TVB1_C4=5;
NC5_C4=0;
TVB4_C1=5;
TVB3_C1=5;
NC6_C1=0;
TVB4_C2=5;
TVB3_C2=5;
NC6_C2=0;
TVB4_C3=5;
TVB3_C3=5;
NC6_C3=0;
TVB4_C4=5;
TVB3_C4=5;
NC6_C4=0;
TVBC4_C1=1;
TVBC3_C1=1;
TVBC2_C1=1;
TVBC1_C1=1;
NC7_C1=0;
TVBC4_C2=1;
TVBC3_C2=1;
TVBC2_C2=1;
TVBC1_C2=1;
NC7_C2=0;
TVBC4_C3=1;
TVBC3_C3=1;
TVBC2_C3=1;
TVBC1_C3=1;
NC7_C3=0;
TVBC4_C4=1;
TVBC3_C4=1;
TVBC2_C4=1;
TVBC1_C4=1;
NC7_C4=0;
IdleTX_C1=0;
IdleRX_C1=0;
NC8_C1=0;
IdleTX_C2=0;
IdleRX_C2=0;
NC8_C2=0;
IdleTX_C3=0;
IdleRX_C3=0;
NC8_C3=0;
IdleTX_C4=0;
IdleRX_C4=0;
NC8_C4=0;

mfile_dir = fileparts(mfilename('fullpath'));
if ~isfile(fullfile(mfile_dir, 'bits_desc.csv')) || ~isfile(fullfile(mfile_dir, 'bits_map.csv'))
    error('SPI:MissingMaps', 'Place bits_desc.csv and bits_map.csv in %s or set SPI_BITS in main.m.', mfile_dir);
end

if ~exist('permute_bits')
    permute_bits=[];
end

if ~exist('LSB_first')
    LSB_first=0;
end


% the code needs "mfile_dir"
%%%%%%%%%%%%%%%%%%%%%%%read bit_desc.csv %%%%%%%%%%%%%%%%%%%%


dataLines = [1, Inf];
opts = delimitedTextImportOptions("NumVariables", 4);

opts.DataLines = dataLines;
opts.Delimiter = ",";


opts.VariableNames = ["VarName", "NumBits", "VarName3", "VarName4"];
opts.VariableTypes = ["string", "double", "double", "double"];


opts.ExtraColumnsRule = "ignore";
opts.EmptyLineRule = "read";


opts = setvaropts(opts, "VarName", "WhitespaceRule", "preserve");
opts = setvaropts(opts, "VarName", "EmptyFieldRule", "auto");


tbl = readtable(fullfile(mfile_dir, 'bits_desc.csv'), opts);


BitName = tbl.VarName;
NumBits = tbl.NumBits;

%%%%%%%%%%%%%%%%%%%%%%% end read bits_desc.csv %%%%%%%%%%%%%%%%%%%%

%%%%%%%%%%%%%%%%%%%%%%% read bits_map.csv %%%%%%%%%%%%%%%%%%%%

opts = delimitedTextImportOptions("NumVariables", 3);


opts.DataLines = dataLines;
opts.Delimiter = ",";


opts.VariableNames = ["Var1", "MapName", "MapBit"];
opts.SelectedVariableNames = ["MapName", "MapBit"];
opts.VariableTypes = ["string", "string", "double"];


opts.ExtraColumnsRule = "ignore";
opts.EmptyLineRule = "read";


opts = setvaropts(opts, "Var1", "WhitespaceRule", "preserve");
opts = setvaropts(opts, ["Var1", "MapName"], "EmptyFieldRule", "auto");


tbl = readtable(fullfile(mfile_dir, 'bits_map.csv'), opts);


MapName = tbl.MapName;
MapBit = tbl.MapBit;


%%%%%%%%%%%%%%%%%%%%%%% end read bits_map.csv %%%%%%%%%%%%%%%%%%%%



ValidBits=1;

for i_counter=[1:size(BitName,1)]
    if ~isvarname(char(BitName(i_counter))) || ~exist(char(BitName(i_counter)), 'var')
        ValidBits=0;
    else
        if (eval(BitName(i_counter))>2^NumBits(i_counter)-1)
            ValidBits=0;
        end
    end
end

if ~ValidBits || ~all(ismember(MapName, BitName))
    error('SPI:InvalidMap', 'Check the bit names and field widths in the SPI configuration.');
end
BitStream = repmat('0', 1, numel(MapName));
for i_counter=1:size(MapName,1)
    x=reverse(dec2bin(eval(MapName(i_counter)),NumBits(find(BitName==MapName(i_counter)))));
    BitStream(i_counter)= x(MapBit(i_counter)+1);
end

BitStream_Array=BitStream;
if ~isempty(permute_bits)
    for i_counter=0:2^size(permute_bits,2)-1
        BitStream(permute_bits)=dec2bin(i_counter,size(permute_bits,2));
        BitStream_Array(i_counter+1,:)=BitStream;
    end
end

if size(BitStream_Array, 2) ~= 6 * 72
    error('SPI:MapLength', 'bits_map.csv must contain 432 bit entries.');
end
if LSB_first == 0
    % CSV rows 1:72 are register 1, rows 73:144 register 2, etc.
    % Transmit bit 71 first within each register, keeping addresses ascending.
    for firstBit = 1:72:432
        cols = firstBit:(firstBit + 71);
        BitStream_Array(:, cols) = BitStream_Array(:, cols(end:-1:1));
    end
end

BitStream=BitStream_Array(1,:);
% Keep the shared settings from main.m when generating BitStream.
if ~exist('rx', 'var')
    rx=0;
end
if ~exist('tx', 'var')
    tx=1;
end
prot=0;
permute_counter=0;
