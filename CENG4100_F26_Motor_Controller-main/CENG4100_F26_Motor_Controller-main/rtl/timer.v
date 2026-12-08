`timescale 1ns/1ps

// D14: Polling timer; counts CPU clock cycles.
// reset_count clears the counter on the rising clock edge.

module timer (
    input  wire        clk,
    input  wire        rst,
    input  wire        reset_count,
    output reg  [31:0] count
);

    always @(posedge clk) begin
        if (rst || reset_count)
            count <= 32'h00000000;
        else
            count <= count + 32'h00000001;
    end

endmodule