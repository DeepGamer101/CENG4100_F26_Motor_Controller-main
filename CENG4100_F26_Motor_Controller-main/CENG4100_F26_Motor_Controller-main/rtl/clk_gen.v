`timescale 1ns/1ps

// 100 MHz board clock -> 47.62 MHz CPU clock.
// R1 is a time (2.9 us): 130 cycles x 21 ns = 2.73 us. 50 MHz met timing by
// only 3 ps and failed after small changes; 21 ns gives ~1 ns of margin.
//
// Synthesis: an MMCM (VCO = 100 MHz x 10 = 1000 MHz, / 21 = 47.62 MHz) and a
// BUFG. Vivado derives the 50 MHz clock constraint automatically from
// create_clock on the clk port, so the XDC needs no change.
// Simulation: a divide-by-2 flip-flop (no Xilinx libraries needed), with
// locked going high after a few cycles like the real MMCM.
//
// Hold the CPU in reset until locked = 1.

module clk_gen (
    input  wire clk_in,     // 100 MHz from pin W5
    output wire clk_out,    // 50 MHz CPU clock
    output wire locked
);

`ifdef SYNTHESIS

    wire clkfb;
    wire clk50_unbuf;

    MMCME2_BASE #(
        .CLKIN1_PERIOD    (10.0),   // 100 MHz in
        .DIVCLK_DIVIDE    (1),
        .CLKFBOUT_MULT_F  (10.0),   // VCO 1000 MHz (legal: 600-1200)
        .CLKOUT0_DIVIDE_F (21.0)    // 1000 / 21 = 47.62 MHz (21 ns)
    ) u_mmcm (
        .CLKIN1   (clk_in),
        .CLKFBIN  (clkfb),
        .CLKFBOUT (clkfb),
        .CLKOUT0  (clk50_unbuf),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (1'b0),
        // unused outputs
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(),
        .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(),
        .CLKOUT6()
    );

    BUFG u_bufg (
        .I(clk50_unbuf),
        .O(clk_out)
    );

`else

    reg clk_div = 1'b0;
    always @(posedge clk_in)
        clk_div <= ~clk_div;
    assign clk_out = clk_div;

    reg [3:0] lock_count = 4'd0;
    always @(posedge clk_in)
        if (lock_count != 4'hF)
            lock_count <= lock_count + 4'd1;
    assign locked = (lock_count == 4'hF);

`endif

endmodule