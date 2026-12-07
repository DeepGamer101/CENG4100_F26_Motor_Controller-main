
`timescale 1ns/1ps

// M5 - ALU Decoder
// Converts RV32I instruction fields into the ALU codes
// defined in docs/interfaces.md.

module alu_decoder (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg  [3:0] alu_op
);

    always @(*) begin
        alu_op = 4'b0000; // Default: ADD

        case (opcode)

            // R-type instructions
            7'b0110011: begin
                case (funct3)
                    3'b000: alu_op = (funct7 == 7'b0100000)
                                      ? 4'b0001 : 4'b0000; // SUB/ADD
                    3'b001: alu_op = 4'b0010; // SLL
                    3'b010: alu_op = 4'b0011; // SLT
                    3'b011: alu_op = 4'b0100; // SLTU
                    3'b100: alu_op = 4'b0101; // XOR
                    3'b101: alu_op = (funct7 == 7'b0100000)
                                      ? 4'b0111 : 4'b0110; // SRA/SRL
                    3'b110: alu_op = 4'b1000; // OR
                    3'b111: alu_op = 4'b1001; // AND
                endcase
            end

            // I-type arithmetic instructions
            7'b0010011: begin
                case (funct3)
                    3'b000: alu_op = 4'b0000; // ADDI
                    3'b010: alu_op = 4'b0011; // SLTI
                    3'b011: alu_op = 4'b0100; // SLTIU
                    3'b100: alu_op = 4'b0101; // XORI
                    3'b110: alu_op = 4'b1000; // ORI
                    3'b111: alu_op = 4'b1001; // ANDI
                    3'b001: alu_op = 4'b0010; // SLLI
                    3'b101: alu_op = funct7[5]
                                      ? 4'b0111 : 4'b0110; // SRAI/SRLI
                endcase
            end

            default: alu_op = 4'b0000; // ADD
        endcase
    end

endmodule
