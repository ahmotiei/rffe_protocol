// Debug only. Pack register i into bits [36*i +: 36] of each input.
// Both banks are asynchronous to the free-running ILA clock.
module rffe_register_monitor (
    input wire clk_50,
    input wire [431:0] shadow_regs,
    input wire [431:0] main_regs
);
    (* ASYNC_REG = "TRUE" *) reg [863:0] meta, synced;
    reg [863:0] previous, snapshot;
    always @(posedge clk_50) begin
        meta <= {main_regs, shadow_regs};
        synced <= meta;
        previous <= synced;
        // Reject transient mixed words during a multi-bit update. This
        // samples slow register values for debug, not a handshake for logic.
        if (previous == synced)
            snapshot <= previous;
    end

    // Keep distinct word names in the debug probes file after synthesis.
    (* KEEP = "TRUE" *) wire [35:0] shadow_reg [0:11];
    (* KEEP = "TRUE" *) wire [35:0] main_reg [0:11];
    for (genvar i = 0; i < 12; i++) begin : ila_words
        assign shadow_reg[i] = snapshot[36*i +: 36];
        assign main_reg[i] = snapshot[432 + 36*i +: 36];
    end

    reg [431:0] last_shadow, last_main;
    always @(posedge clk_50) begin
        last_shadow <= snapshot[431:0];
        last_main <= snapshot[863:432];
    end
    wire shadow_changed = snapshot[431:0] != last_shadow;
    wire main_changed = snapshot[863:432] != last_main;

    rffe_ila capture (
        .clk(clk_50),
        .probe0 (shadow_reg[0]),
        .probe1 (shadow_reg[1]),
        .probe2 (shadow_reg[2]),
        .probe3 (shadow_reg[3]),
        .probe4 (shadow_reg[4]),
        .probe5 (shadow_reg[5]),
        .probe6 (shadow_reg[6]),
        .probe7 (shadow_reg[7]),
        .probe8 (shadow_reg[8]),
        .probe9 (shadow_reg[9]),
        .probe10(shadow_reg[10]),
        .probe11(shadow_reg[11]),
        .probe12(main_reg[0]),
        .probe13(main_reg[1]),
        .probe14(main_reg[2]),
        .probe15(main_reg[3]),
        .probe16(main_reg[4]),
        .probe17(main_reg[5]),
        .probe18(main_reg[6]),
        .probe19(main_reg[7]),
        .probe20(main_reg[8]),
        .probe21(main_reg[9]),
        .probe22(main_reg[10]),
        .probe23(main_reg[11]),
        .probe24(shadow_changed),
        .probe25(main_changed)
    );
endmodule
