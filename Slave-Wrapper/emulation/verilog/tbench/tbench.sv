`timescale 1ns/1fs

module tbench();

localparam CLK_PERIOD = 13.33ns;

wire [3:0] SA_0 = 4'b1010;
reg DV_0_0;
reg [3:0] CS_0_0;
reg [35:0] Data_0_1;
reg P_0_1;
reg DV_0_1;
reg [3:0] CS_0_1;

reg SCLOCK = 0;
reg SDATA = 0;
reg DELAYED_SDATA = 0;
reg SDATA_OE = 0;
reg DELAYED_SDATA_OE = 0;
reg por_n = 0;

always @(SDATA) begin
  #(CLK_PERIOD/4) DELAYED_SDATA <= SDATA;
end

always @(SDATA_OE) begin
  #(CLK_PERIOD/4) DELAYED_SDATA_OE <= SDATA_OE;
end

wire sdata = (DELAYED_SDATA_OE)? DELAYED_SDATA : 1'bz;
wire sdata_in = sdata;

wire [3:0] btns = {3'b111, por_n};
wire [3:0] leds;

integer i;

initial begin
  #(100ns);
  por_n <= 1;
  #(100ns);
  // Write
  // SSC
  SDATA <= 0;
  SDATA_OE <= 1;
  #(CLK_PERIOD/2)
  SDATA <= 1;
  #(CLK_PERIOD/2)
  SDATA <= 0;
  #(CLK_PERIOD/2)
  // BC
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // SA
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // RA
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  // RW_bar
  SCLOCK = 0;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // P
  SCLOCK = 1;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  // Data-in
  repeat(18) begin
    SCLOCK = 0;
    SDATA <= 0;
    #(CLK_PERIOD/2);
    SCLOCK = 1;
    SDATA <= 1;
    #(CLK_PERIOD/2);
  end
  // P
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  // BP
  SCLOCK = 1;
  SDATA <= 0;
  SDATA_OE <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  #(CLK_PERIOD/2);
  // DV
  SCLOCK = 0;
  DV_0_0 <= sdata_in;
  #(CLK_PERIOD/2);
  // CS
  SCLOCK = 1;
  CS_0_0[3] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  CS_0_0[2] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  CS_0_0[1] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  CS_0_0[0] <= sdata_in;
  #(CLK_PERIOD/2);
  SDATA <= 0;
  SDATA_OE <= 1;
  #(CLK_PERIOD)
  #(100ns);
  // Strobe
  // SSC
  SDATA <= 1;
  #(CLK_PERIOD/2)
  SDATA <= 0;
  #(CLK_PERIOD/2)
  // BC
  SCLOCK = 1;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  SDATA <= 0;
  #(CLK_PERIOD/2)
  SCLOCK = 1;
  SDATA_OE <= 0;
  #(CLK_PERIOD/2)
  SCLOCK = 0;
  #(CLK_PERIOD/2)
  SDATA <= 0;
  SDATA_OE <= 1;
  #(CLK_PERIOD)
  #(100ns);
  // Read
  // SSC
  SDATA <= 0;
  SDATA_OE <= 1;
  #(CLK_PERIOD/2)
  SDATA <= 1;
  #(CLK_PERIOD/2)
  SDATA <= 0;
  #(CLK_PERIOD/2)
  // BC
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // SA
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // RA
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  // RW_bar
  SCLOCK = 0;
  SDATA <= 1;
  #(CLK_PERIOD/2);
  // P
  SCLOCK = 1;
  SDATA <= 0;
  #(CLK_PERIOD/2);
  // BP
  SCLOCK = 0;
  SDATA <= 0;
  SDATA_OE <= 0;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  #(CLK_PERIOD/2);
  // Data-in
  i = 35;
  repeat(18) begin
    SCLOCK = 1;
    Data_0_1[i] <= sdata_in;
    #(CLK_PERIOD/2);
    SCLOCK = 0;
    Data_0_1[i-1] <= sdata_in;
    #(CLK_PERIOD/2);
    i = i - 2;
  end
  // P
  SCLOCK = 1;
  P_0_1 <= sdata_in;
  #(CLK_PERIOD/2);
  // DV
  SCLOCK = 0;
  DV_0_1 <= sdata_in;
  #(CLK_PERIOD/2);
  // CS
  SCLOCK = 1;
  CS_0_1[3] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  CS_0_1[2] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 1;
  CS_0_1[1] <= sdata_in;
  #(CLK_PERIOD/2);
  SCLOCK = 0;
  CS_0_1[0] <= sdata_in;
  #(CLK_PERIOD/2);
  if ((DV_0_0 === 1) &&
      (CS_0_0 === (4'hf & (1 + 0 + 1 + 0 + 1 + 0 + 0 + 1 + 1 + 0 + 1 + 0))) && // SA_0 + 4'h9 + 4'ha
      (Data_0_1 === 36'h555555555) &&
      (P_0_1 === 1) &&
      (DV_0_1 === 1) &&
      (CS_0_1 === (4'hf & (1 + 0 + 1 + 0 + 1 + 0 + 0 + 1 + 1 + 0 + 1 + 0)))) begin // SA_0 + 4'h9 + 4'ha
    $write("** TEST PASSED **\n");
    $finish(0);
  end else begin
    $write("** TEST FAILED **\n");
    $finish(1);
  end
end

board #(.DEV_ADRS(4'b1010)) board_inst(
  .SCLOCK(SCLOCK),
  .SDATA(sdata),
  .btns(btns),
  .leds(leds)
);

endmodule
