`timescale 1ns/1ps

module tb_timer;

    reg clk;
    reg rst;
    reg reset_count;
    wire [31:0] count;

    integer checks;
    integer errors;

    timer dut (
        .clk(clk),
        .rst(rst),
        .reset_count(reset_count),
        .count(count)
    );

    always #5 clk = ~clk;

    task check32;
        input [255:0] name;
        input [31:0] actual;
        input [31:0] expected;
        begin
            checks = checks + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got 0x%08h, expected 0x%08h",
                         name, actual, expected);
            end
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        reset_count = 0;
        checks = 0;
        errors = 0;

        // Reset clears the count.
        @(posedge clk);
        #1;
        check32("reset_zero", count, 32'h00000000);

        // Holding reset keeps the count at zero.
        @(posedge clk);
        #1;
        check32("reset_held", count, 32'h00000000);

        // Release reset away from the rising edge.
        @(negedge clk);
        rst = 0;

        @(posedge clk);
        #1;
        check32("first_cycle", count, 32'h00000001);

        repeat (4) @(posedge clk);
        #1;
        check32("five_cycles", count, 32'h00000005);

        // A software reset request clears the count.
        @(negedge clk);
        reset_count = 1;

        @(posedge clk);
        #1;
        check32("software_reset", count, 32'h00000000);

        @(negedge clk);
        reset_count = 0;

        @(posedge clk);
        #1;
        check32("resume_counting", count, 32'h00000001);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED (%0d errors)", errors);

        $finish;
    end

    `ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_timer);
    end
    `endif

endmodule