
`timescale 1ns/1ps

// M5 - RV32I Immediate Generator
// Supports I, S, B, U and J immediate formats.
// Combinational logic: no additional clock cycles.

module imm_gen (
    input  wire [31:0] instr,
    output reg  [31:0] imm
);

    wire [6:0] opcode;
    assign opcode = instr[6:0];

    always @(*) begin
        imm = 32'b0;

        case (opcode)

            // I-type: arithmetic immediates, loads, JALR
            7'b0010011,
            7'b0000011,
            7'b1100111: begin
                imm = {{20{instr[31]}}, instr[31:20]};
            end

            // S-type: stores
            7'b0100011: begin
                imm = {{20{instr[31]}},
                       instr[31:25], instr[11:7]};
            end

            // B-type: conditional branches
            7'b1100011: begin
                imm = {{19{instr[31]}},
                       instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};
            end

            // U-type: LUI, AUIPC
            7'b0110111,
            7'b0010111: begin
                imm = {instr[31:12], 12'b0};
            end

            // J-type: JAL
            7'b1101111: begin
                imm = {{11{instr[31]}},
                       instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};
            end

            default: imm = 32'b0;

        endcase
    end

endmodule
