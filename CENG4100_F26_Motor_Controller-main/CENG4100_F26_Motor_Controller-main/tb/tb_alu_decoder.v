
`timescale 1ns/1ps

module tb_alu_decoder;

    reg  [6:0] opcode;
    reg  [2:0] funct3;
    reg  [6:0] funct7;
    wire [3:0] alu_op;

    integer checks;
    integer failures;

    alu_decoder dut (
        .opcode(opcode),
        .funct3(funct3),
        .funct7(funct7),
        .alu_op(alu_op)
    );

    task check;
        input [6:0] test_opcode;
        input [2:0] test_funct3;
        input [6:0] test_funct7;
        input [3:0] expected;
        begin
            opcode = test_opcode;
            funct3 = test_funct3;
            funct7 = test_funct7;
            #1;
            checks = checks + 1;

            if (alu_op !== expected) begin
                $display("FAIL: opcode=%b funct3=%b funct7=%b expected=%b got=%b",
                         opcode, funct3, funct7, expected, alu_op);
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        checks = 0;
        failures = 0;

        // R-type instructions
        check(7'b0110011, 3'b000, 7'b0000000, 4'b0000); // ADD
        check(7'b0110011, 3'b000, 7'b0100000, 4'b0001); // SUB
        check(7'b0110011, 3'b001, 7'b0000000, 4'b0010); // SLL
        check(7'b0110011, 3'b010, 7'b0000000, 4'b0011); // SLT
        check(7'b0110011, 3'b011, 7'b0000000, 4'b0100); // SLTU
        check(7'b0110011, 3'b100, 7'b0000000, 4'b0101); // XOR
        check(7'b0110011, 3'b101, 7'b0000000, 4'b0110); // SRL
        check(7'b0110011, 3'b101, 7'b0100000, 4'b0111); // SRA
        check(7'b0110011, 3'b110, 7'b0000000, 4'b1000); // OR
        check(7'b0110011, 3'b111, 7'b0000000, 4'b1001); // AND

        // I-type arithmetic instructions
        check(7'b0010011, 3'b000, 7'b0000000, 4'b0000); // ADDI
        check(7'b0010011, 3'b010, 7'b0000000, 4'b0011); // SLTI
        check(7'b0010011, 3'b011, 7'b0000000, 4'b0100); // SLTIU
        check(7'b0010011, 3'b100, 7'b0000000, 4'b0101); // XORI
        check(7'b0010011, 3'b110, 7'b0000000, 4'b1000); // ORI
        check(7'b0010011, 3'b111, 7'b0000000, 4'b1001); // ANDI
        check(7'b0010011, 3'b001, 7'b0000000, 4'b0010); // SLLI
        check(7'b0010011, 3'b101, 7'b0000000, 4'b0110); // SRLI
        check(7'b0010011, 3'b101, 7'b0100000, 4'b0111); // SRAI

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d", failures, checks);

        $finish;
    end

endmodule
