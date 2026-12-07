
`timescale 1ns/1ps

// M5 - Program Counter Register
// D1: Single-cycle processor
// Active-high synchronous reset.
// PC updates on each rising clock edge.

module pc_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    always @(posedge clk) begin
        if (rst)
            pc <= 32'h00000000;
        else
            pc <= pc_next;
    end

endmodule
