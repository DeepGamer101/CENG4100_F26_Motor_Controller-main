`timescale 1ns/1ps

// Seven-segment scan driver for the Basys 3 (memory map: SEG = four hex
// digits). Shows value[15:0] as four hex digits, digit 3 on the left.
//
// The four digits share segment lines, so they are lit one at a time.
// Each digit is on for 2^SCAN_BITS clocks: at 50 MHz and SCAN_BITS = 16
// that is 1.3 ms per digit, a 190 Hz refresh, which looks steady.
// seg[0..6] = segments a..g; seg, dp and an are active low (Basys 3).

module sevenseg #(
    parameter integer SCAN_BITS = 16
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] value,
    output reg  [6:0]  seg,
    output wire        dp,
    output reg  [3:0]  an
);

    reg [SCAN_BITS+1:0] scan;

    always @(posedge clk) begin
        if (rst)
            scan <= 0;
        else
            scan <= scan + 1'b1;
    end

    wire [1:0] digit = scan[SCAN_BITS+1:SCAN_BITS];

    reg [3:0] nibble;
    always @(*) begin
        case (digit)
            2'd0: nibble = value[3:0];
            2'd1: nibble = value[7:4];
            2'd2: nibble = value[11:8];
            default: nibble = value[15:12];
        endcase
    end

    // Active-high patterns, bit 0 = a ... bit 6 = g; inverted at the output.
    reg [6:0] pattern;
    always @(*) begin
        case (nibble)
            4'h0: pattern = 7'h3F;  4'h1: pattern = 7'h06;
            4'h2: pattern = 7'h5B;  4'h3: pattern = 7'h4F;
            4'h4: pattern = 7'h66;  4'h5: pattern = 7'h6D;
            4'h6: pattern = 7'h7D;  4'h7: pattern = 7'h07;
            4'h8: pattern = 7'h7F;  4'h9: pattern = 7'h6F;
            4'hA: pattern = 7'h77;  4'hB: pattern = 7'h7C;
            4'hC: pattern = 7'h39;  4'hD: pattern = 7'h5E;
            4'hE: pattern = 7'h79;  default: pattern = 7'h71;   // F
        endcase
    end

    always @(*) begin
        seg = ~pattern;
        an  = ~(4'b0001 << digit);
    end

    assign dp = 1'b1;   // decimal point off

endmodule