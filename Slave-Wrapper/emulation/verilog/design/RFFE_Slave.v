module RFFE_Slave #(
  parameter NUM_REGS = 12,
  parameter EMULATION = 0
) (
  // input SCLOCK,
  input sclock_i,
  // inout SDATA,
  input sdata_i,
  output sdata_o,
  output sdata_oen,
  // input [3:0] SA,
  input [3:0] dev_address,
  input por_n,
  input [6:0] temperature_in,
  output [(NUM_REGS)*36-1:0] Registers,
  output [(NUM_REGS)*36-1:0] Shadow_Registers
);

// PDUW0204CDG HANDINST_PDUW0204CDG_u_0 (.I(1'b0), .DS(1'b0), .OEN(1'b1), .PE(1'b1), .IE(1'b1), .PAD(SA[0]), .C(dev_address[0]));
// PDUW0204CDG HANDINST_PDUW0204CDG_u_1 (.I(1'b0), .DS(1'b0), .OEN(1'b1), .PE(1'b1), .IE(1'b1), .PAD(SA[1]), .C(dev_address[1]));
// PDUW0204CDG HANDINST_PDUW0204CDG_u_2 (.I(1'b0), .DS(1'b0), .OEN(1'b1), .PE(1'b1), .IE(1'b1), .PAD(SA[2]), .C(dev_address[2]));
// PDUW0204CDG HANDINST_PDUW0204CDG_u_3 (.I(1'b0), .DS(1'b0), .OEN(1'b1), .PE(1'b1), .IE(1'b1), .PAD(SA[3]), .C(dev_address[3]));

wire sdata_oen_mask;
reg sdata_oen_reg;
wire sdata_oen_masked = sdata_oen_reg | sdata_oen_mask;
reg sdata_o_neg;
reg sdata_o_pos;

assign sdata_oen = sdata_oen_masked;

// PDUW0408CDG HANDINST_PDUW0408CDG_u_0 (.I(1'b0), .DS(1'b0), .OEN(1'b1), .PE(1'b0), .IE(1'b1), .PAD(SCLOCK), .C(sclock_i));
// PDUW0408CDG HANDINST_PDUW0408CDG_u_1 (.I(sdata_o), .DS(1'b0), .OEN(sdata_oen), .PE(1'b0), .IE(1'b1), .PAD(SDATA), .C(sdata_i));

// SSC Start

wire reset1;
wire reset2;

generate
    if (EMULATION) begin
        ODDR #(
            .DDR_CLK_EDGE("OPPOSITE_EDGE"), // "OPPOSITE_EDGE" or "SAME_EDGE"
            .INIT(1'b0),    // Initial value of Q: 1'b0 or 1'b1
            .SRTYPE("SYNC") // Set/Reset type: "SYNC" or "ASYNC"
        ) ODDR_inst (
            .Q(sdata_o),      // 1-bit DDR output
            .C(sclock_i),     // 1-bit clock input
            .CE(1'b1),        // 1-bit clock enable input
            .D1(sdata_o_pos), // 1-bit data input (positive edge)
            .D2(sdata_o_neg), // 1-bit data input (negative edge)
            .R(1'b0),         // 1-bit reset
            .S(1'b0)          // 1-bit set
        );
        assign reset1 = sclock_i;
        assign reset2 = reset1;
    end else begin
        oddr HANDINST_oddr_u0 (
            .clk(sclock_i),
            .D1(sdata_o_neg),
            .D2(sdata_o_pos),
            .Q(sdata_o)
        );
        DEL0 HANDINST_reset_1 (.I(sclock_i), .Z(reset1));
        DEL0 HANDINST_reset_2 (.I(reset1),   .Z(reset2));
    end
endgenerate

reg SSC1, SSC2;
wire effective_por_n = ((por_n == 1'b0) || (reset2 == 1'b1) || (sdata_oen_masked == 1'b0))? 1'b0 : 1'b1;

always @(posedge sdata_i or negedge effective_por_n) begin
  if (~effective_por_n) begin
    SSC1 <= 1'b0;
  end else begin
    SSC1 <= 1'b1;
  end
end

always @(negedge sdata_i or negedge effective_por_n) begin
  if (~effective_por_n) begin
    SSC2 <= 1'b0;
  end else begin
    SSC2 <= SSC1;
  end
end

wire SSC = SSC2;
// SSC End

reg sdata_p1_neg;
reg [35:0] Main_Registers_Array [0:NUM_REGS-1];
reg [35:0] Shadow_Registers_Array [0:NUM_REGS-1];
reg [4:0] counter;
reg [3:0] reg_slave_address;
reg [3:0] reg_address;
reg [35:0] reg_data_in;
reg RW_bar;
assign sdata_oen_mask = ((RW_bar == 1'b0) && (counter == 5'd24))? 1'b1 : 1'b0;
reg P1;
wire calculated_P1 = ~((^reg_slave_address) ^ RW_bar ^ (^reg_address));
wire calculated_P2_write = ~(^reg_data_in);
reg DV;
wire DV_temp = (RW_bar)? ((P1 == calculated_P1)? 1'b1 : 1'b0) : (((P1 == calculated_P1) && (sdata_i == calculated_P2_write))? 1'b1 : 1'b0);
reg [35:0] data_out;
reg [35:0] data_out_temp;
wire data_out_neg = data_out_temp[35];
wire data_out_pos = data_out_temp[34];
wire calculated_P2_read = ~(^data_out);
wire [35:0] temp_data = (RW_bar)? data_out : reg_data_in;
wire [3:0] checksum = reg_slave_address[3] + reg_slave_address[2] + reg_slave_address[1] + reg_slave_address[0] +
                      reg_address[3] + reg_address[2] + reg_address[1] + reg_address[0] +
                      temp_data[35] + temp_data[34] + temp_data[33] + temp_data[32] +
                      temp_data[31] + temp_data[30] + temp_data[29] + temp_data[28] +
                      temp_data[27] + temp_data[26] + temp_data[25] + temp_data[24] +
                      temp_data[23] + temp_data[22] + temp_data[21] + temp_data[20] +
                      temp_data[19] + temp_data[18] + temp_data[17] + temp_data[16] +
                      temp_data[15] + temp_data[14] + temp_data[13] + temp_data[12] +
                      temp_data[11] + temp_data[10] + temp_data[9]  + temp_data[8]  +
                      temp_data[7]  + temp_data[6]  + temp_data[5]  + temp_data[4]  +
                      temp_data[3]  + temp_data[2]  + temp_data[1]  + temp_data[0];

wire dev_is_selected = (reg_slave_address == dev_address)? 1'b1 : 1'b0;

genvar gi;
generate for(gi = 0; gi < NUM_REGS; gi = gi + 1) begin
  assign Registers[(gi+1)*36-1 : gi*36] = Main_Registers_Array[gi];
  assign Shadow_Registers[(gi+1)*36-1 : gi*36] = Shadow_Registers_Array[gi];
end
endgenerate

reg [6:0] last_temperature;
reg [6:0] temp_temperature_p1;
reg [6:0] temp_temperature_p2;
reg [6:0] temp_temperature_p3;

always @(posedge sclock_i or negedge por_n) begin
    if (~por_n) begin
        last_temperature <= 0;
        temp_temperature_p1 <= 0;
        temp_temperature_p2 <= 0;
        temp_temperature_p3 <= 0;
    end else begin
        temp_temperature_p1 <= temperature_in;
        temp_temperature_p2 <= temp_temperature_p1;
        temp_temperature_p3 <= temp_temperature_p2;
        if ((temp_temperature_p1[6:3] == temp_temperature_p2[6:3]) &&
            (temp_temperature_p2[6:3] == temp_temperature_p3[6:3])) begin
            last_temperature <= temp_temperature_p3;
        end
    end
end

// SDATA Dir
always @(negedge sclock_i or negedge por_n) begin
  if (~por_n) begin
    sdata_oen_reg <= 1'b1;
  end else begin
    if (counter >= 5'd27) begin
      sdata_oen_reg <= 1'b1;
    end else if (dev_is_selected) begin
      if (counter == 5'd6) begin
        if (RW_bar) begin
          if (P1 == calculated_P1) begin
            sdata_oen_reg <= 1'b0;
          end
        end
      end else if (counter == 5'd24) begin
        if (~RW_bar) begin
          if (P1 == calculated_P1) begin
            sdata_oen_reg <= 1'b0;
          end
        end
      end
    end else begin
      sdata_oen_reg <= 1'b1;
    end
  end
end

integer i;

always @(negedge sclock_i or negedge por_n) begin
  if (~por_n) begin
    sdata_p1_neg <= 1'b0;
  end else begin
    if (counter == 5'd0) begin
      sdata_p1_neg <= sdata_i;
    end
  end
end

always @(posedge sclock_i or negedge por_n) begin
  if (~por_n) begin
    //for (i = 0; i < NUM_REGS; i = i + 1) begin
    //  Main_Registers_Array[i] <= {36{1'b0}};
    //  Shadow_Registers_Array[i] <= {36{1'b0}};
    //end
    Main_Registers_Array[0]    <= {4{9'b000000000}};
    Shadow_Registers_Array[0]  <= {4{9'b000000000}};
    Main_Registers_Array[1]    <= {4{9'b000000000}};
    Shadow_Registers_Array[1]  <= {4{9'b000000000}};
    Main_Registers_Array[2]    <= {4{9'b000000000}};
    Shadow_Registers_Array[2]  <= {4{9'b000000000}};
    Main_Registers_Array[3]    <= {4{9'b000000000}};
    Shadow_Registers_Array[3]  <= {4{9'b000000000}};
    Main_Registers_Array[4]    <= {4{9'b000000000}};
    Shadow_Registers_Array[4]  <= {4{9'b000000000}};
    Main_Registers_Array[5]    <= {4{9'b001000100}};
    Shadow_Registers_Array[5]  <= {4{9'b001000100}};
    Main_Registers_Array[6]    <= {4{9'b001000110}};
    Shadow_Registers_Array[6]  <= {4{9'b001000110}};
    Main_Registers_Array[7]    <= {4{9'b001010101}};
    Shadow_Registers_Array[7]  <= {4{9'b001010101}};
    Main_Registers_Array[8]    <= {4{9'b001010101}};
    Shadow_Registers_Array[8]  <= {4{9'b001010101}};
    Main_Registers_Array[9]    <= {4{9'b001010101}};
    Shadow_Registers_Array[9]  <= {4{9'b001010101}};
    Main_Registers_Array[10]   <= {4{9'b001010101}};
    Shadow_Registers_Array[10] <= {4{9'b001010101}};
    Main_Registers_Array[11]   <= {4{9'b000000000}};
    Shadow_Registers_Array[11] <= {4{9'b000000000}};
  end else begin
    if (counter == 5'd0) begin
      if ((sdata_p1_neg == 1'b1) && (sdata_i == 1'b0)) begin
        for (i = 0; i < NUM_REGS; i = i + 1) begin
          Main_Registers_Array[i] <= Shadow_Registers_Array[i];
        end
      end
    end else if (counter == 5'd24) begin
      if ((dev_is_selected == 1'b1) && (reg_address < NUM_REGS) && (RW_bar == 1'b0) && (DV == 1'b1)) begin
        Shadow_Registers_Array[reg_address] <= reg_data_in;
      end
    end
  end
end

wire counter_rst = ((por_n == 1'b0) || (SSC == 1'b1))? 1'b1 : 1'b0;

always @(posedge sclock_i or posedge counter_rst) begin
  if (counter_rst) begin
    counter <= {5{1'b0}};
  end else begin
    counter <= counter + 1;
  end
end

always @(posedge sclock_i or posedge SSC) begin
  if (SSC) begin
    reg_slave_address[3] <= 1'b0;
    reg_slave_address[1] <= 1'b0;
    RW_bar <= 1'b0;
    reg_address[3] <= 1'b0;
    reg_address[1] <= 1'b0;
    reg_data_in[35] <= 1'b0;
    reg_data_in[33] <= 1'b0;
    reg_data_in[31] <= 1'b0;
    reg_data_in[29] <= 1'b0;
    reg_data_in[27] <= 1'b0;
    reg_data_in[25] <= 1'b0;
    reg_data_in[23] <= 1'b0;
    reg_data_in[21] <= 1'b0;
    reg_data_in[19] <= 1'b0;
    reg_data_in[17] <= 1'b0;
    reg_data_in[15] <= 1'b0;
    reg_data_in[13] <= 1'b0;
    reg_data_in[11] <= 1'b0;
    reg_data_in[9] <= 1'b0;
    reg_data_in[7] <= 1'b0;
    reg_data_in[5] <= 1'b0;
    reg_data_in[3] <= 1'b0;
    reg_data_in[1] <= 1'b0;
    DV <= 1'b0;
    sdata_o_pos <= 1'b0;
    data_out_temp <= {36{1'b0}};
  end else begin
    if (counter == 5'd4) begin
      data_out_temp <= data_out;
    end else if (counter > 5'd4) begin
      data_out_temp <= {data_out_temp[33:0], 2'b00};
    end
    if (counter == 5'd0) begin
      reg_slave_address[3] <= sdata_i;
    end else if (counter == 5'd1) begin
      reg_slave_address[1] <= sdata_i;
    end else if (counter == 5'd2) begin
      reg_address[3] <= sdata_i;
    end else if (counter == 5'd3) begin
      reg_address[1] <= sdata_i;
    end else if (counter == 5'd4) begin
      RW_bar <= sdata_i;
    end else if (counter == 5'd5) begin
      reg_data_in[35] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd6) begin
      reg_data_in[33] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd7) begin
      reg_data_in[31] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd8) begin
      reg_data_in[29] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd9) begin
      reg_data_in[27] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd10) begin
      reg_data_in[25] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd11) begin
      reg_data_in[23] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd12) begin
      reg_data_in[21] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd13) begin
      reg_data_in[19] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd14) begin
      reg_data_in[17] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd15) begin
      reg_data_in[15] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd16) begin
      reg_data_in[13] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd17) begin
      reg_data_in[11] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd18) begin
      reg_data_in[9] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd19) begin
      reg_data_in[7] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd20) begin
      reg_data_in[5] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd21) begin
      reg_data_in[3] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd22) begin
      reg_data_in[1] <= sdata_i;
      sdata_o_pos <= data_out_pos;
    end else if (counter == 5'd23) begin
      DV <= DV_temp;
      sdata_o_pos <= DV_temp;
    end else if (counter == 5'd24) begin
      sdata_o_pos <= checksum[2];
    end else if (counter == 5'd25) begin
      sdata_o_pos <= checksum[0];
    end else if (counter == 5'd26) begin
      sdata_o_pos <= 1'b0;
    end
  end
end

always @(negedge sclock_i or posedge SSC) begin
  if (SSC) begin
    reg_slave_address[2] <= 1'b0;
    reg_slave_address[0] <= 1'b0;
    reg_address[2] <= 1'b0;
    reg_address[0] <= 1'b0;
    P1 <= 1'b0;
    reg_data_in[34] <= 1'b0;
    reg_data_in[32] <= 1'b0;
    reg_data_in[30] <= 1'b0;
    reg_data_in[28] <= 1'b0;
    reg_data_in[26] <= 1'b0;
    reg_data_in[24] <= 1'b0;
    reg_data_in[22] <= 1'b0;
    reg_data_in[20] <= 1'b0;
    reg_data_in[18] <= 1'b0;
    reg_data_in[16] <= 1'b0;
    reg_data_in[14] <= 1'b0;
    reg_data_in[12] <= 1'b0;
    reg_data_in[10] <= 1'b0;
    reg_data_in[8] <= 1'b0;
    reg_data_in[6] <= 1'b0;
    reg_data_in[4] <= 1'b0;
    reg_data_in[2] <= 1'b0;
    reg_data_in[0] <= 1'b0;
    sdata_o_neg <= 1'b0;
    data_out <= {36{1'b0}};
  end else begin
    if (counter == 5'd1) begin
      reg_slave_address[2] <= sdata_i;
    end else if (counter == 5'd2) begin
      reg_slave_address[0] <= sdata_i;
    end else if (counter == 5'd3) begin
      reg_address[2] <= sdata_i;
    end else if (counter == 5'd4) begin
      reg_address[0] <= sdata_i;
      data_out <= ((reg_address[3:1] == 3'b111) && (sdata_i == 1'b1))?
                    {{29{1'b0}}, last_temperature} :
                    (({reg_address[3:1], sdata_i} < NUM_REGS) ? Main_Registers_Array[{reg_address[3:1], sdata_i}] : 32'h0);
    end else if (counter == 5'd5) begin
      P1 <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd6) begin
      reg_data_in[34] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd7) begin
      reg_data_in[32] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd8) begin
      reg_data_in[30] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd9) begin
      reg_data_in[28] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd10) begin
      reg_data_in[26] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd11) begin
      reg_data_in[24] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd12) begin
      reg_data_in[22] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd13) begin
      reg_data_in[20] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd14) begin
      reg_data_in[18] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd15) begin
      reg_data_in[16] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd16) begin
      reg_data_in[14] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd17) begin
      reg_data_in[12] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd18) begin
      reg_data_in[10] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd19) begin
      reg_data_in[8] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd20) begin
      reg_data_in[6] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd21) begin
      reg_data_in[4] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd22) begin
      reg_data_in[2] <= sdata_i;
      sdata_o_neg <= data_out_neg;
    end else if (counter == 5'd23) begin
      reg_data_in[0] <= sdata_i;
      sdata_o_neg <= calculated_P2_read;
    end else if (counter == 5'd24) begin
      sdata_o_neg <= checksum[3];
    end else if (counter == 5'd25) begin
      sdata_o_neg <= checksum[1];
    end else if (counter == 5'd26) begin
      sdata_o_neg <= 1'b0;
    end
  end
end

endmodule
