`timescale 1ns/1ps

// M5 - Main Decoder Testbench

module tb_main_decoder;

    reg [6:0] opcode;

    wire reg_write;
    wire mem_write;
    wire alu_src_imm;
    wire alu_a_pc;
    wire [1:0] result_src;
    wire branch;
    wire jal;
    wire jalr;
    wire illegal;

    wire [9:0] actual;

    integer checks;
    integer failures;

    main_decoder dut (
        .opcode(opcode),
        .reg_write(reg_write),
        .mem_write(mem_write),
        .alu_src_imm(alu_src_imm),
        .alu_a_pc(alu_a_pc),
        .result_src(result_src),
        .branch(branch),
        .jal(jal),
        .jalr(jalr),
        .illegal(illegal)
    );

    assign actual = {
        reg_write,
        mem_write,
        alu_src_imm,
        alu_a_pc,
        result_src,
        branch,
        jal,
        jalr,
        illegal
    };

    task check;
        input [6:0] test_opcode;
        input [9:0] expected;
        begin
            opcode = test_opcode;
            #1;
            checks = checks + 1;

            if (actual !== expected) begin
                $display(
                    "FAIL opcode=%b expected=%b got=%b",
                    opcode, expected, actual
                );
                failures = failures + 1;
            end
            else begin
                $display("PASS opcode=%b", opcode);
            end
        end
    endtask

    initial begin
        checks = 0;
        failures = 0;

        // Test 1: R-type
        check(7'b0110011, 10'b1000000000);

        // Test 2: I-type arithmetic
        check(7'b0010011, 10'b1010000000);

        // Test 3: Load
        check(7'b0000011, 10'b1010010000);

        // Test 4: Store
        check(7'b0100011, 10'b0110000000);

        // Test 5: Branch
        check(7'b1100011, 10'b0000001000);

        // Test 6: JAL
        check(7'b1101111, 10'b1000100100);

        // Test 7: JALR
        check(7'b1100111, 10'b1010100010);

        // Test 8: LUI
        check(7'b0110111, 10'b1000110000);

        // Test 9: AUIPC
        check(7'b0010111, 10'b1011000000);

        // Test 10: FENCE
        check(7'b0001111, 10'b0000000000);

        // Test 11: Unsupported opcode
        check(7'b1111111, 10'b0000000001);

        // Test 12: Zero instruction
        check(7'b0000000, 10'b0000000001);

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d",
                     failures, checks);

        $finish;
    end

endmodule