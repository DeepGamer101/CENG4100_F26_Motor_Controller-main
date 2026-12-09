`timescale 1ns/1ps

// Seven-segment driver unit test. Expected segment patterns are written
// from the Basys 3 reference manual (segments a..g, active low).

module tb_sevenseg;
    integer errors = 0;
    integer checks = 0;

    reg         clk = 1'b0;
    reg         rst = 1'b1;
    reg  [15:0] value = 16'h0000;
    wire [6:0]  seg;
    wire        dp;
    wire [3:0]  an;

    // SCAN_BITS = 2: each digit lasts 4 clocks, so the test runs fast.
    sevenseg #(.SCAN_BITS(2)) dut (
        .clk(clk), .rst(rst), .value(value), .seg(seg), .dp(dp), .an(an)
    );

    always #5 clk = ~clk;

    task check(input [255:0] name, input [31:0] got, input [31:0] expected);
        begin
            checks = checks + 1;
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got %b, expected %b", name, got, expected);
            end
        end
    endtask

    // Active-low patterns for each hex digit (bit 0 = a ... bit 6 = g).
    function [6:0] low_pattern(input [3:0] n);
        case (n)
            4'h0: low_pattern = 7'b1000000;  4'h1: low_pattern = 7'b1111001;
            4'h2: low_pattern = 7'b0100100;  4'h3: low_pattern = 7'b0110000;
            4'h4: low_pattern = 7'b0011001;  4'h5: low_pattern = 7'b0010010;
            4'h6: low_pattern = 7'b0000010;  4'h7: low_pattern = 7'b1111000;
            4'h8: low_pattern = 7'b0000000;  4'h9: low_pattern = 7'b0010000;
            4'hA: low_pattern = 7'b0001000;  4'hB: low_pattern = 7'b0000011;
            4'hC: low_pattern = 7'b1000110;  4'hD: low_pattern = 7'b0100001;
            4'hE: low_pattern = 7'b0000110;  default: low_pattern = 7'b0001110;
        endcase
    endfunction

    integer cyc, d, seen;
    reg [3:0] expect_nib;

    // Watch every clock for one full scan; check the lit digit each time.
    task scan_check(input [15:0] v);
        begin
            value = v;
            seen = 0;
            for (cyc = 0; cyc < 16; cyc = cyc + 1) begin
                @(negedge clk);
                check("one anode low", (an == 4'b1110) || (an == 4'b1101) ||
                                       (an == 4'b1011) || (an == 4'b0111), 1);
                for (d = 0; d < 4; d = d + 1)
                    if (an[d] == 1'b0) begin
                        expect_nib = v >> (4 * d);
                        check("segments", seg, low_pattern(expect_nib));
                        seen = seen | (1 << d);
                    end
                check("dp off", dp, 1);
            end
            check("all four digits lit in one scan", seen, 4'b1111);
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 1'b0;
        scan_check(16'h1234);
        scan_check(16'hABCD);
        scan_check(16'hE0F9);
        scan_check(16'h8765);
        scan_check(16'h0000);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("%0d of %0d CHECKS FAILED", errors, checks);
        $finish;
    end
endmodule