`timescale 1ns/1ps

// D14: Polling timer peripheral.
// Counts CPU clock cycles and wraps naturally after 0xFFFFFFFF.
// reset_count is asserted when software writes 1 to TIMER_CTRL.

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