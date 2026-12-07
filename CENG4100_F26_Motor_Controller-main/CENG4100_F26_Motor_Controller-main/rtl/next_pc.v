
`timescale 1ns/1ps

// ============================================================
// M5 - Next Program Counter Logic
// D1: Single-cycle RV32I processor
//
// Normal execution: PC + 4
// Taken branch:     PC + immediate
// JAL:              PC + immediate
// JALR:             (rs1_data + immediate) & ~1
//
// This module is combinational.
// ============================================================

module next_pc (
    input  wire [31:0] pc,
    input  wire [31:0] rs1_data,
    input  wire [31:0] imm,
    input  wire        branch,
    input  wire        branch_taken,
    input  wire        jal,
    input  wire        jalr,
    output reg  [31:0] pc_next
);

    // Separate address calculations support D6
    wire [31:0] pc_plus4;
    wire [31:0] branch_target;
    wire [31:0] jalr_target;

    assign pc_plus4      = pc + 32'd4;
    assign branch_target = pc + imm;
    assign jalr_target   = (rs1_data + imm) & 32'hFFFFFFFE;

    always @(*) begin
        // Default: next sequential instruction
        pc_next = pc_plus4;

        if (jalr) begin
            pc_next = jalr_target;
        end
        else if (jal) begin
            pc_next = branch_target;
        end
        else if (branch && branch_taken) begin
            pc_next = branch_target;
        end
    end

endmodule
