
`timescale 1ns/1ps

// ============================================================
// M5 - Next Program Counter Testbench
//
// Tests:
// 1. Normal PC + 4
// 2. Branch not taken
// 3. Branch taken
// 4. Backward branch
// 5. JAL
// 6. JALR target alignment
// 7. JALR negative offset
// 8. Sequential execution from PC = 0
// ============================================================

module tb_next_pc;

    reg  [31:0] pc;
    reg  [31:0] rs1_data;
    reg  [31:0] imm;
    reg         branch;
    reg         branch_taken;
    reg         jal;
    reg         jalr;

    wire [31:0] pc_next;

    integer checks;
    integer failures;

    // Device Under Test
    next_pc dut (
        .pc(pc),
        .rs1_data(rs1_data),
        .imm(imm),
        .branch(branch),
        .branch_taken(branch_taken),
        .jal(jal),
        .jalr(jalr),
        .pc_next(pc_next)
    );

    // Check the calculated next PC
    task check_pc;
        input [31:0] expected;
        begin
            #1;
            checks = checks + 1;

            if (pc_next !== expected) begin
                $display(
                    "FAIL: expected=%h got=%h",
                    expected, pc_next
                );
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        checks = 0;
        failures = 0;

        pc = 32'h00000100;
        rs1_data = 32'd0;
        imm = 32'd0;
        branch = 0;
        branch_taken = 0;
        jal = 0;
        jalr = 0;

        // Test 1: Normal PC + 4
        check_pc(32'h00000104);

        // Test 2: Branch not taken
        branch = 1;
        imm = 32'h00000020;
        check_pc(32'h00000104);

        // Test 3: Branch taken
        branch_taken = 1;
        check_pc(32'h00000120);

        // Test 4: Backward branch (-4)
        imm = 32'hFFFFFFFC;
        check_pc(32'h000000FC);

        // Test 5: JAL
        branch = 0;
        branch_taken = 0;
        jal = 1;
        imm = 32'h00000040;
        check_pc(32'h00000140);

        // Test 6: JALR clears target bit 0
        jal = 0;
        jalr = 1;
        rs1_data = 32'h00000201;
        imm = 32'd4;
        check_pc(32'h00000204);

        // Test 7: JALR negative offset
        rs1_data = 32'h00000200;
        imm = 32'hFFFFFFFC;
        check_pc(32'h000001FC);

        // Test 8: Sequential execution from PC = 0
        jalr = 0;
        pc = 32'h00000000;
        check_pc(32'h00000004);

        // Final test results
        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d",
                     failures, checks);

        $finish;
    end

endmodule
