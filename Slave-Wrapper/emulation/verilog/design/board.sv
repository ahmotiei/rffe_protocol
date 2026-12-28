module board #(parameter DEV_ADRS = 4'b1010) (
  inout  wire protocol_select, // 1: RFFE   0: SPI
  inout  wire rffe_sclock,
  inout  wire rffe_sdata,
  inout  wire [4:0] shared_pad,
  input  wire [3:0] btns,
  output wire [3:0] leds,
  input  wire clk_50
);

    wire reset_n;
    wire protocol_select_i;
    wire rffe_sclock_i;
    wire rffe_sdata_i;
    wire [4:0] shared_pad_i;
    wire rffe_sdata_o;
    wire rffe_sdata_oen;
    wire [3:2] shared_pad_o;
    wire [3:2] shared_pad_oen;
    wire [3:2] shared_pad_pe;

    assign reset_n = btns[0];
    assign leds[3:2] = shared_pad_pe;
    assign leds[1:0] = shared_pad_i[1:0];

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) protocol_select_inst (
        .O(protocol_select_i),         // Buffer output
        .IO(protocol_select),          // Buffer inout port (connect directly to top-level port)
        .I(),                          // Buffer input
        .T(1'b1)                       // 3-state enable input, high=input, low=output
    );

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) rffe_sdata_inst (
        .O(rffe_sdata_i),         // Buffer output
        .IO(rffe_sdata),          // Buffer inout port (connect directly to top-level port)
        .I(rffe_sdata_o),         // Buffer input
        .T(rffe_sdata_oen)        // 3-state enable input, high=input, low=output
    );

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) rffe_sclock_inst (
        .O(rffe_sclock_i),         // Buffer output
        .IO(rffe_sclock),          // Buffer inout port (connect directly to top-level port)
        .I(),                      // Buffer input
        .T(1'b1)                   // 3-state enable input, high=input, low=output
    );
    
    // **********************
    // **** SHARED PADS *****
    // **********************

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) shared_pad0_inst (
        .O(shared_pad_i[0]),         // Buffer output
        .IO(shared_pad[0]),          // Buffer inout port (connect directly to top-level port)
        .I(),                        // Buffer input
        .T(1'b1)                     // 3-state enable input, high=input, low=output
    );
    
    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) shared_pad1_inst (
        .O(shared_pad_i[1]),         // Buffer output
        .IO(shared_pad[1]),          // Buffer inout port (connect directly to top-level port)
        .I(),                        // Buffer input
        .T(1'b1)                     // 3-state enable input, high=input, low=output
    );

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) shared_pad2_inst (
        .O(shared_pad_i[2]),         // Buffer output
        .IO(shared_pad[2]),          // Buffer inout port (connect directly to top-level port)
        .I(shared_pad_o[2]),         // Buffer input
        .T(shared_pad_oen[2])        // 3-state enable input, high=input, low=output
    );

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) shared_pad3_inst (
        .O(shared_pad_i[3]),         // Buffer output
        .IO(shared_pad[3]),          // Buffer inout port (connect directly to top-level port)
        .I(shared_pad_o[3]),         // Buffer input
        .T(shared_pad_oen[3])        // 3-state enable input, high=input, low=output
    );

    IOBUF #(
        .DRIVE(16), // Specify the output drive strength
        .IBUF_LOW_PWR("FALSE"), // Low Power - "TRUE", High Performance = "FALSE"
        .IOSTANDARD("DEFAULT"), // Specify the I/O standard
        .SLEW("FAST") // Specify the output slew rate
    ) shared_pad4_inst (
        .O(shared_pad_i[4]),         // Buffer output
        .IO(shared_pad[4]),          // Buffer inout port (connect directly to top-level port)
        .I(),                        // Buffer input
        .T(1'b1)                     // 3-state enable input, high=input, low=output
    );

    Slave_Wrapper #(.EMULATION(1'b1)) Slave_Wrapper_inst (
        .protocol_select_i  (protocol_select_i),
        .rffe_sclock_i      (rffe_sclock_i),
        .rffe_sdata_i       (rffe_sdata_i),
        .shared_pad_i       (shared_pad_i),
        .rffe_sdata_o       (rffe_sdata_o),
        .rffe_sdata_oen     (rffe_sdata_oen),
        .shared_pad_o       (shared_pad_o),
        .shared_pad_oen     (shared_pad_oen),
        .shared_pad_pe      (shared_pad_pe),
        .MUX_Reg01_B8_0     (),
        .MUX_Reg01_B17_9    (),
        .MUX_Reg01_B26_18   (),
        .MUX_Reg01_B35_27   (),
        .Reg2_B8_0          (),
        .Reg2_B17_9         (),
        .Reg2_B26_18        (),
        .Reg2_B35_27        (),
        .Reg3_B8_0          (),
        .Reg3_B17_9         (),
        .Reg3_B26_18        (),
        .Reg3_B35_27        (),
        .Reg4_B8_0          (),
        .Reg4_B17_9         (),
        .Reg4_B26_18        (),
        .Reg4_B35_27        (),
        .Reg5_B8_0          (),
        .Reg5_B17_9         (),
        .Reg5_B26_18        (),
        .Reg5_B35_27        (),
        .Reg6_B8_0          (),
        .Reg6_B17_9         (),
        .Reg6_B26_18        (),
        .Reg6_B35_27        (),
        .Reg7_B8_0          (),
        .Reg7_B17_9         (),
        .Reg7_B26_18        (),
        .Reg7_B35_27        (),
        .Reg8_B8_0          (),
        .Reg8_B17_9         (),
        .Reg8_B26_18        (),
        .Reg8_B35_27        (),
        .Reg9_B8_0          (),
        .Reg9_B17_9         (),
        .Reg9_B26_18        (),
        .Reg9_B35_27        (),
        .Reg10_B8_0         (),
        .Reg10_B17_9        (),
        .Reg10_B26_18       (),
        .Reg10_B35_27       (),
        .Reg11_B8_0         (),
        .Reg11_B17_9        (),
        .Reg11_B26_18       (),
        .Reg11_B35_27       (),
        .por_n              (reset_n),
        .RxEn               (1'b0),
        .temperature_in     (7'h0)
    );

    wire [431:0] probe0;
    
    wire [71:0] reg1;
    wire [71:0] reg2;
    wire [71:0] reg3;
    wire [71:0] reg4;
    wire [71:0] reg5;
    wire [71:0] reg6;
    
    assign reg1 = Slave_Wrapper_inst.shift_register.PRG001_072;
    assign reg2 = Slave_Wrapper_inst.shift_register.PRG072_144;
    assign reg3 = Slave_Wrapper_inst.shift_register.PRG144_216;
    assign reg4 = Slave_Wrapper_inst.shift_register.PRG216_288;
    assign reg5 = Slave_Wrapper_inst.shift_register.PRG288_360;
    assign reg6 = Slave_Wrapper_inst.shift_register.PRG360_432;
    
    assign probe0 = {reg6, reg5, reg4, reg3, reg2, reg1};

    ila_0 ila_inst (
        .clk(clk_50), // input wire clk
        .probe0(probe0) // input wire [431:0] probe0
    );


endmodule
