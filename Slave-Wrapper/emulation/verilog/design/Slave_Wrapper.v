module Slave_Wrapper #(
    parameter EMULATION = 0
) (
  // pad input
  input protocol_select_i, // 1: RFFE   0: SPI
  input rffe_sclock_i,
  input rffe_sdata_i,
  input [4:0] shared_pad_i,
  // pad output
  output rffe_sdata_o,
  output rffe_sdata_oen,
  output [3:2] shared_pad_o,
  output [3:2] shared_pad_oen,
  output [3:2] shared_pad_pe,
  // reg output
  output [8:0] MUX_Reg01_B8_0,
  output [8:0] MUX_Reg01_B17_9,
  output [8:0] MUX_Reg01_B26_18,
  output [8:0] MUX_Reg01_B35_27,
  output [8:0] Reg2_B8_0,
  output [8:0] Reg2_B17_9,
  output [8:0] Reg2_B26_18,
  output [8:0] Reg2_B35_27,
  output [8:0] Reg3_B8_0,
  output [8:0] Reg3_B17_9,
  output [8:0] Reg3_B26_18,
  output [8:0] Reg3_B35_27,
  output [8:0] Reg4_B8_0,
  output [8:0] Reg4_B17_9,
  output [8:0] Reg4_B26_18,
  output [8:0] Reg4_B35_27,
  output [8:0] Reg5_B8_0,
  output [8:0] Reg5_B17_9,
  output [8:0] Reg5_B26_18,
  output [8:0] Reg5_B35_27,
  output [8:0] Reg6_B8_0,
  output [8:0] Reg6_B17_9,
  output [8:0] Reg6_B26_18,
  output [8:0] Reg6_B35_27,
  output [8:0] Reg7_B8_0,
  output [8:0] Reg7_B17_9,
  output [8:0] Reg7_B26_18,
  output [8:0] Reg7_B35_27,
  output [8:0] Reg8_B8_0,
  output [8:0] Reg8_B17_9,
  output [8:0] Reg8_B26_18,
  output [8:0] Reg8_B35_27,
  output [8:0] Reg9_B8_0,
  output [8:0] Reg9_B17_9,
  output [8:0] Reg9_B26_18,
  output [8:0] Reg9_B35_27,
  output [8:0] Reg10_B8_0,
  output [8:0] Reg10_B17_9,
  output [8:0] Reg10_B26_18,
  output [8:0] Reg10_B35_27,
  output [8:0] Reg11_B8_0,
  output [8:0] Reg11_B17_9,
  output [8:0] Reg11_B26_18,
  output [8:0] Reg11_B35_27,
  // misc input
  input por_n,
  input RxEn,
  input [6:0] temperature_in,
  // Read-only taps for the FPGA debugger, before the register mux.
  output [431:0] RFFE_Registers,
  output [431:0] RFFE_Shadow_Registers
);

wire [(12*36)-1:0] SPI_Registers;
wire spi_cs_n;
wire spi_clk_in;
wire spi_data_in;
wire spi_clk_out;
wire spi_data_out;

`ifdef RFFE_WITH_SPI
SpiShiftRegister shift_register(
  .PRG001_072(SPI_Registers[71:0]),
  .PRG072_144(SPI_Registers[143:72]),
  .PRG144_216(SPI_Registers[215:144]),
  .PRG216_288(SPI_Registers[287:216]),
  .PRG288_360(SPI_Registers[359:288]),
  .PRG360_432(SPI_Registers[431:360]),

  .temperature_in(temperature_in),
  .areset_n(por_n),
  .cs_n    (spi_cs_n),
  .clk_in  (spi_clk_in),
  .data_in (spi_data_in),
  .clk_out (spi_clk_out),
  .data_out(spi_data_out)
);

localparam SPI_ENABLED = 1'b1;
`else
// The RFFE project can be built without the optional SPI source.
localparam SPI_ENABLED = 1'b0;
assign SPI_Registers = 432'b0;
assign spi_clk_out = 1'b0;
assign spi_data_out = 1'b0;
`endif

wire [3:0] rffe_dev_address;

RFFE_Slave #(.EMULATION(EMULATION)) RFFE_Slave_inst0(
  .sclock_i       (rffe_sclock_i),
  .sdata_i        (rffe_sdata_i),
  .sdata_o        (rffe_sdata_o),
  .sdata_oen      (rffe_sdata_oen),
  .dev_address    (rffe_dev_address),
  .por_n          (por_n),
  .temperature_in (temperature_in),
  .Registers      (RFFE_Registers),
  .Shadow_Registers(RFFE_Shadow_Registers)
);

// Shared Digital Pads
//
// RFFE:   0 --> dev_adrs[0], 1 --> dev_adrs[1], 2 --> dev_adrs[2], 3 --> dev_adrs[3], 4 --> NA
// SPI:    0 --> cs         , 1 --> clk_in     , 2 <-- data_out   , 3 <-- clk_out    , 4 --> data_in
//
assign rffe_dev_address = (protocol_select_i)? shared_pad_i[3:0] : 4'b0000;
generate
    if(EMULATION) begin
        assign shared_pad_pe[2] = protocol_select_i;
        assign shared_pad_pe[3] = protocol_select_i;
        assign shared_pad_oen[2] = protocol_select_i | ~SPI_ENABLED;
        assign shared_pad_oen[3] = protocol_select_i | ~SPI_ENABLED;
    end else begin
        BUFFD0 HANDINST_shared_pad_pe_2 ( .I(protocol_select_i), .Z(shared_pad_pe[2]) );
        BUFFD0 HANDINST_shared_pad_pe_3 ( .I(protocol_select_i), .Z(shared_pad_pe[3]) );
        BUFFD0 HANDINST_shared_pad_oen_2 ( .I(protocol_select_i), .Z(shared_pad_oen[2]) );
        BUFFD0 HANDINST_shared_pad_oen_3 ( .I(protocol_select_i), .Z(shared_pad_oen[3]) );
    end
endgenerate

assign shared_pad_o = (protocol_select_i)? 2'b00 : {spi_clk_out, spi_data_out};
assign spi_cs_n = (protocol_select_i)? 1'b1 : shared_pad_i[0];
assign spi_clk_in = (protocol_select_i)? 1'b0 : shared_pad_i[1];
assign spi_data_in = (protocol_select_i)? 1'b0 : shared_pad_i[4];

// Register Muxes
assign MUX_Reg01_B8_0   = (protocol_select_i)? ((RxEn)? RFFE_Registers[8:0] : RFFE_Registers[44:36]) :
                                               ((RxEn)? SPI_Registers[8:0] : SPI_Registers[44:36]);
assign MUX_Reg01_B17_9  = (protocol_select_i)? ((RxEn)? RFFE_Registers[17:9] : RFFE_Registers[53:45]) :
                                               ((RxEn)? SPI_Registers[17:9] : SPI_Registers[53:45]);
assign MUX_Reg01_B26_18 = (protocol_select_i)? ((RxEn)? RFFE_Registers[26:18] : RFFE_Registers[62:54]) :
                                               ((RxEn)? SPI_Registers[26:18] : SPI_Registers[62:54]);
assign MUX_Reg01_B35_27 = (protocol_select_i)? ((RxEn)? RFFE_Registers[35:27] : RFFE_Registers[71:63]) :
                                               ((RxEn)? SPI_Registers[35:27] : SPI_Registers[71:63]);
assign Reg2_B8_0    = (protocol_select_i)? RFFE_Registers[(1*36)+44:(1*36)+36] : SPI_Registers[(1*36)+44:(1*36)+36];
assign Reg2_B17_9   = (protocol_select_i)? RFFE_Registers[(1*36)+53:(1*36)+45] : SPI_Registers[(1*36)+53:(1*36)+45];
assign Reg2_B26_18  = (protocol_select_i)? RFFE_Registers[(1*36)+62:(1*36)+54] : SPI_Registers[(1*36)+62:(1*36)+54];
assign Reg2_B35_27  = (protocol_select_i)? RFFE_Registers[(1*36)+71:(1*36)+63] : SPI_Registers[(1*36)+71:(1*36)+63];
assign Reg3_B8_0    = (protocol_select_i)? RFFE_Registers[(2*36)+44:(2*36)+36] : SPI_Registers[(2*36)+44:(2*36)+36];
assign Reg3_B17_9   = (protocol_select_i)? RFFE_Registers[(2*36)+53:(2*36)+45] : SPI_Registers[(2*36)+53:(2*36)+45];
assign Reg3_B26_18  = (protocol_select_i)? RFFE_Registers[(2*36)+62:(2*36)+54] : SPI_Registers[(2*36)+62:(2*36)+54];
assign Reg3_B35_27  = (protocol_select_i)? RFFE_Registers[(2*36)+71:(2*36)+63] : SPI_Registers[(2*36)+71:(2*36)+63];
assign Reg4_B8_0    = (protocol_select_i)? RFFE_Registers[(3*36)+44:(3*36)+36] : SPI_Registers[(3*36)+44:(3*36)+36];
assign Reg4_B17_9   = (protocol_select_i)? RFFE_Registers[(3*36)+53:(3*36)+45] : SPI_Registers[(3*36)+53:(3*36)+45];
assign Reg4_B26_18  = (protocol_select_i)? RFFE_Registers[(3*36)+62:(3*36)+54] : SPI_Registers[(3*36)+62:(3*36)+54];
assign Reg4_B35_27  = (protocol_select_i)? RFFE_Registers[(3*36)+71:(3*36)+63] : SPI_Registers[(3*36)+71:(3*36)+63];
assign Reg5_B8_0    = (protocol_select_i)? RFFE_Registers[(4*36)+44:(4*36)+36] : SPI_Registers[(4*36)+44:(4*36)+36];
assign Reg5_B17_9   = (protocol_select_i)? RFFE_Registers[(4*36)+53:(4*36)+45] : SPI_Registers[(4*36)+53:(4*36)+45];
assign Reg5_B26_18  = (protocol_select_i)? RFFE_Registers[(4*36)+62:(4*36)+54] : SPI_Registers[(4*36)+62:(4*36)+54];
assign Reg5_B35_27  = (protocol_select_i)? RFFE_Registers[(4*36)+71:(4*36)+63] : SPI_Registers[(4*36)+71:(4*36)+63];
assign Reg6_B8_0    = (protocol_select_i)? RFFE_Registers[(5*36)+44:(5*36)+36] : SPI_Registers[(5*36)+44:(5*36)+36];
assign Reg6_B17_9   = (protocol_select_i)? RFFE_Registers[(5*36)+53:(5*36)+45] : SPI_Registers[(5*36)+53:(5*36)+45];
assign Reg6_B26_18  = (protocol_select_i)? RFFE_Registers[(5*36)+62:(5*36)+54] : SPI_Registers[(5*36)+62:(5*36)+54];
assign Reg6_B35_27  = (protocol_select_i)? RFFE_Registers[(5*36)+71:(5*36)+63] : SPI_Registers[(5*36)+71:(5*36)+63];
assign Reg7_B8_0    = (protocol_select_i)? RFFE_Registers[(6*36)+44:(6*36)+36] : SPI_Registers[(6*36)+44:(6*36)+36];
assign Reg7_B17_9   = (protocol_select_i)? RFFE_Registers[(6*36)+53:(6*36)+45] : SPI_Registers[(6*36)+53:(6*36)+45];
assign Reg7_B26_18  = (protocol_select_i)? RFFE_Registers[(6*36)+62:(6*36)+54] : SPI_Registers[(6*36)+62:(6*36)+54];
assign Reg7_B35_27  = (protocol_select_i)? RFFE_Registers[(6*36)+71:(6*36)+63] : SPI_Registers[(6*36)+71:(6*36)+63];
assign Reg8_B8_0    = (protocol_select_i)? RFFE_Registers[(7*36)+44:(7*36)+36] : SPI_Registers[(7*36)+44:(7*36)+36];
assign Reg8_B17_9   = (protocol_select_i)? RFFE_Registers[(7*36)+53:(7*36)+45] : SPI_Registers[(7*36)+53:(7*36)+45];
assign Reg8_B26_18  = (protocol_select_i)? RFFE_Registers[(7*36)+62:(7*36)+54] : SPI_Registers[(7*36)+62:(7*36)+54];
assign Reg8_B35_27  = (protocol_select_i)? RFFE_Registers[(7*36)+71:(7*36)+63] : SPI_Registers[(7*36)+71:(7*36)+63];
assign Reg9_B8_0    = (protocol_select_i)? RFFE_Registers[(8*36)+44:(8*36)+36] : SPI_Registers[(8*36)+44:(8*36)+36];
assign Reg9_B17_9   = (protocol_select_i)? RFFE_Registers[(8*36)+53:(8*36)+45] : SPI_Registers[(8*36)+53:(8*36)+45];
assign Reg9_B26_18  = (protocol_select_i)? RFFE_Registers[(8*36)+62:(8*36)+54] : SPI_Registers[(8*36)+62:(8*36)+54];
assign Reg9_B35_27  = (protocol_select_i)? RFFE_Registers[(8*36)+71:(8*36)+63] : SPI_Registers[(8*36)+71:(8*36)+63];
assign Reg10_B8_0   = (protocol_select_i)? RFFE_Registers[(9*36)+44:(9*36)+36] : SPI_Registers[(9*36)+44:(9*36)+36];
assign Reg10_B17_9  = (protocol_select_i)? RFFE_Registers[(9*36)+53:(9*36)+45] : SPI_Registers[(9*36)+53:(9*36)+45];
assign Reg10_B26_18 = (protocol_select_i)? RFFE_Registers[(9*36)+62:(9*36)+54] : SPI_Registers[(9*36)+62:(9*36)+54];
assign Reg10_B35_27 = (protocol_select_i)? RFFE_Registers[(9*36)+71:(9*36)+63] : SPI_Registers[(9*36)+71:(9*36)+63];
assign Reg11_B8_0   = (protocol_select_i)? RFFE_Registers[(10*36)+44:(10*36)+36] : SPI_Registers[(10*36)+44:(10*36)+36];
assign Reg11_B17_9  = (protocol_select_i)? RFFE_Registers[(10*36)+53:(10*36)+45] : SPI_Registers[(10*36)+53:(10*36)+45];
assign Reg11_B26_18 = (protocol_select_i)? RFFE_Registers[(10*36)+62:(10*36)+54] : SPI_Registers[(10*36)+62:(10*36)+54];
assign Reg11_B35_27 = (protocol_select_i)? RFFE_Registers[(10*36)+71:(10*36)+63] : SPI_Registers[(10*36)+71:(10*36)+63];

endmodule
