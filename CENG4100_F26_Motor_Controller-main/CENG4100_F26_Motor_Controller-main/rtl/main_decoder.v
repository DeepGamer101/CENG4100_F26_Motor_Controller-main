
`timescale 1ns/1ps

// ============================================================
// M5 - RV32I Main Decoder
// D7: Main decoder + separate ALU decoder
//
// result_src:
// 00 = ALU result
// 01 = Data memory
// 10 = PC + 4
// 11 = Immediate (LUI)
//
// alu_a_pc = 1 selects PC as ALU operand A (AUIPC)
// alu_src_imm = 1 selects immediate as ALU operand B
//
// Unsupported opcodes disable writes and assert illegal.
// D9 halt behavior is implemented by the integrating core.
// ============================================================

module main_decoder (
    input  wire [6:0] opcode,

    output reg        reg_write,
    output reg        mem_write,
    output reg        alu_src_imm,
    output reg        alu_a_pc,
    output reg  [1:0] result_src,
    output reg        branch,
    output reg        jal,
    output reg        jalr,
    output reg        illegal
);

    always @(*) begin
        // Safe defaults
        reg_write   = 1'b0;
        mem_write   = 1'b0;
        alu_src_imm = 1'b0;
        alu_a_pc    = 1'b0;
        result_src  = 2'b00;
        branch      = 1'b0;
        jal         = 1'b0;
        jalr        = 1'b0;
        illegal     = 1'b0;

        case (opcode)

            // R-type arithmetic
            7'b0110011: begin
                reg_write = 1'b1;
            end

            // I-type arithmetic
            7'b0010011: begin
                reg_write   = 1'b1;
                alu_src_imm = 1'b1;
            end

            // Load
            7'b0000011: begin
                reg_write   = 1'b1;
                alu_src_imm = 1'b1;
                result_src  = 2'b01;
            end

            // Store
            7'b0100011: begin
                mem_write   = 1'b1;
                alu_src_imm = 1'b1;
            end

            // Conditional branch
            7'b1100011: begin
                branch = 1'b1;
            end

            // JAL
            7'b1101111: begin
                reg_write  = 1'b1;
                jal        = 1'b1;
                result_src = 2'b10;
            end

            // JALR
            7'b1100111: begin
                reg_write   = 1'b1;
                jalr        = 1'b1;
                result_src  = 2'b10;
                alu_src_imm = 1'b1;
            end

            // LUI
            7'b0110111: begin
                reg_write  = 1'b1;
                result_src = 2'b11;
            end

            // AUIPC (PC + immediate)
            7'b0010111: begin
                reg_write   = 1'b1;
                alu_a_pc    = 1'b1;
                alu_src_imm = 1'b1;
            end

            // FENCE: no operation in our in-order core
            7'b0001111: begin
                // No writes; PC advances normally.
            end

            // Unsupported opcode
            default: begin
                illegal = 1'b1;
            end

        endcase
    end

endmodule
