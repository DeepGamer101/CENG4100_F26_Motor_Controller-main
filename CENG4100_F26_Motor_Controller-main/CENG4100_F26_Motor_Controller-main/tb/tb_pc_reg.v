
`timescale 1ns/1ps

// M5 - Program Counter Register Testbench
// Tests synchronous reset, PC updates, and jump targets.

module tb_pc_reg;

    reg clk;
    reg rst;
    reg [31:0] pc_next;
    wire [31:0] pc;

    integer checks;
    integer failures;

    // Device Under Test
    pc_reg dut (
        .clk(clk),
        .rst(rst),
        .pc_next(pc_next),
        .pc(pc)
    );

    // 10 ns clock period
    always #5 clk = ~clk;

    task check_pc;
        input [31:0] expected;
        begin
            #1;
            checks = checks + 1;

            if (pc !== expected) begin
                $display("FAIL: expected PC=%h, got=%h",
                         expected, pc);
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        pc_next = 32'h00000004;
        checks = 0;
        failures = 0;

        // Test 1: Reset PC to zero
        @(posedge clk);
        check_pc(32'h00000000);

        // Test 2: PC updates to address 4
        @(negedge clk);
        rst = 0;
        pc_next = 32'h00000004;
        @(posedge clk);
        check_pc(32'h00000004);

        // Test 3: PC updates to address 8
        @(negedge clk);
        pc_next = 32'h00000008;
        @(posedge clk);
        check_pc(32'h00000008);

        // Test 4: Branch or jump to address 0x100
        @(negedge clk);
        pc_next = 32'h00000100;
        @(posedge clk);
        check_pc(32'h00000100);

        // Test 5: Reset takes priority
        @(negedge clk);
        rst = 1;
        pc_next = 32'h00000200;
        @(posedge clk);
        check_pc(32'h00000000);

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d",
                     failures, checks);

        $finish;
    end

endmodule
