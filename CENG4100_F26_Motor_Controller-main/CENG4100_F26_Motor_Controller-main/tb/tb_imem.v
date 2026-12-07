`timescale 1ns/1ps

// M5 - Instruction Memory Testbench
// Tests 4 KB memory, word addressing,
// instruction loading, and invalid addresses.

module tb_imem;

    reg  [31:0] addr;
    wire [31:0] instr;

    reg [31:0] expected_mem [0:1023];

    integer checks;
    integer failures;

    imem dut (
        .addr(addr),
        .instr(instr)
    );

    task check_instr;
        input [31:0] test_addr;
        input [31:0] expected;
        begin
            addr = test_addr;
            #1;
            checks = checks + 1;

            if (instr !== expected) begin
                $display(
                    "FAIL: addr=%h expected=%h got=%h",
                    addr, expected, instr
                );
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        checks = 0;
        failures = 0;

        // Load reference instruction image
        $readmemh("imem.mem", expected_mem);

        // Test 1: First instruction
        check_instr(32'h00000000, expected_mem[0]);

        // Test 2: Second instruction
        check_instr(32'h00000004, expected_mem[1]);

        // Test 3: Third instruction
        check_instr(32'h00000008, expected_mem[2]);

        // Test 4: Middle of memory
        check_instr(32'h00000800, expected_mem[512]);

        // Test 5: Last valid word
        check_instr(32'h00000FFC, expected_mem[1023]);

        // Test 6: Address outside 4 KB
        check_instr(32'h00001000, 32'h00000000);

        // Test 7: Invalid upper address
        check_instr(32'h00004000, 32'h00000000);

        // Test 8: Misaligned instruction address
        check_instr(32'h00000002, 32'h00000000);

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d",
                     failures, checks);

        $finish;
    end

endmodule