
module SpiShiftRegister (
    output logic [71:0] PRG001_072,
    output logic [71:0] PRG072_144,
    output logic [71:0] PRG144_216,
    output logic [71:0] PRG216_288,
    output logic [71:0] PRG288_360,
    output logic [71:0] PRG360_432,

    input areset_n,
    input cs_n,
    input clk_in,
    input data_in,
    output clk_out,
    output logic data_out,
    input [6:0] temperature_in
);
    localparam BLOCK_DATA_SIZE = 72;
    localparam HEADER_SIZE = 8;
    localparam TEMPERATURE_SIZE = 7 + 1;
    localparam SPI_TRANSFER_SIZE = TEMPERATURE_SIZE + BLOCK_DATA_SIZE + HEADER_SIZE;
    logic [SPI_TRANSFER_SIZE-1:0] shift_register;
    logic [6:0] temperature_register;
    logic [6:0] last_temperature;
    logic [6:0] temp_temperature_p1;
    logic [6:0] temp_temperature_p2;
    logic [6:0] temp_temperature_p3;
    wire [HEADER_SIZE-1:0] header;

assign header = shift_register[SPI_TRANSFER_SIZE-1:(BLOCK_DATA_SIZE + TEMPERATURE_SIZE)];
assign clk_out = clk_in;

localparam CNT_WIDTH = $clog2(SPI_TRANSFER_SIZE);
reg [CNT_WIDTH-1:0] counter;

always_ff @(posedge cs_n, posedge clk_in) begin
    if (cs_n) begin
        counter <= 0;
    end
    else begin
        if (counter == (SPI_TRANSFER_SIZE-1)) begin
          counter <= 0;
        end else begin
          counter <= counter + 1;
        end
    end
end

always_ff @(negedge areset_n, posedge clk_in) begin
    if (~areset_n) begin
        temperature_register <= 0;
    end
    else begin
        if (counter <= (BLOCK_DATA_SIZE + HEADER_SIZE)) begin
            temperature_register <= last_temperature;
        end else begin
            temperature_register <= {temperature_register[5:0], 1'b0};
        end
    end
end

always_ff @(negedge areset_n, posedge clk_in) begin
    if (~areset_n) begin
        shift_register <= 0;
    end
    else begin
        if (~cs_n) begin
            shift_register[0] <= data_in;
            shift_register[SPI_TRANSFER_SIZE-1:1] <= shift_register[SPI_TRANSFER_SIZE-2:0];
        end
    end
end

always_ff @(negedge areset_n, posedge clk_in) begin
    if (~areset_n) begin
        last_temperature <= 0;
        temp_temperature_p1 <= 0;
        temp_temperature_p2 <= 0;
        temp_temperature_p3 <= 0;
    end
    else begin
        temp_temperature_p1 <= temperature_in;
        temp_temperature_p2 <= temp_temperature_p1;
        temp_temperature_p3 <= temp_temperature_p2;
        if ((temp_temperature_p1[6:3] == temp_temperature_p2[6:3]) &&
            (temp_temperature_p2[6:3] == temp_temperature_p3[6:3])) begin
            last_temperature <= temp_temperature_p3;
        end
    end
end

always_ff @(negedge areset_n, negedge clk_in) begin
    if (~areset_n) begin
        data_out <= 0;
    end
    else begin
        if (counter <= (BLOCK_DATA_SIZE + HEADER_SIZE)) begin
            data_out <= shift_register[SPI_TRANSFER_SIZE-1];
        end else begin
            data_out <= temperature_register[TEMPERATURE_SIZE-2];
        end
    end
end

always_ff @(negedge areset_n, posedge cs_n) begin
    if (~areset_n) begin
        PRG001_072[71:0] <= {{4{9'b000000000}}, {4{9'b000000000}}};
        PRG072_144[71:0] <= {{4{9'b000000000}}, {4{9'b000000000}}};
        PRG144_216[71:0] <= {{4{9'b001000100}}, {4{9'b000000000}}};
        PRG216_288[71:0] <= {{4{9'b001010101}}, {4{9'b001000110}}};
        PRG288_360[71:0] <= {{4{9'b001010101}}, {4{9'b001010101}}};
        PRG360_432[71:0] <= {{4{9'b000000000}}, {4{9'b001010101}}};
    end
    else begin
        if (header == 1) begin
            PRG001_072[71:0] <= shift_register[79:8];
        end
        if (header == 2) begin
            PRG072_144[71:0] <= shift_register[79:8];
        end
        if (header == 3) begin
            PRG144_216[71:0] <= shift_register[79:8];
        end
        if (header == 4) begin
            PRG216_288[71:0] <= shift_register[79:8];
        end
        if (header == 5) begin
            PRG288_360[71:0] <= shift_register[79:8];
        end
        if (header == 6) begin
            PRG360_432[71:0] <= shift_register[79:8];
        end
    end

end

endmodule
