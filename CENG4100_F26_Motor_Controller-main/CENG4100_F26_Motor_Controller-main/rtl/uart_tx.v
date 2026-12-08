`timescale 1ns/1ps

// D14: Polling UART transmitter.
// A start request is accepted only when busy is low.
// Sends the least significant data bit first.

module uart_tx #(
    parameter integer CLK_HZ = 100000000,
    parameter integer BAUD   = 115200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire [7:0] data,
    output reg        tx,
    output reg        busy
);

    localparam integer CLKS_PER_BIT =
        (CLK_HZ + BAUD / 2) / BAUD;

    reg [31:0] baud_count;
    reg [9:0] frame;
    reg [3:0] bit_index;

    always @(posedge clk) begin
        if (rst) begin
            tx         <= 1'b1;
            busy       <= 1'b0;
            baud_count <= 32'd0;
            frame      <= 10'h3FF;
            bit_index  <= 4'd0;
        end
        else if (!busy) begin
            tx <= 1'b1;

            if (start) begin
                // Frame: stop bit, eight data bits, start bit.
                frame      <= {1'b1, data, 1'b0};
                tx         <= 1'b0;
                busy       <= 1'b1;
                bit_index  <= 4'd0;
                baud_count <= CLKS_PER_BIT - 1;
            end
        end
        else if (baud_count != 0) begin
            baud_count <= baud_count - 32'd1;
        end
        else if (bit_index == 4'd9) begin
            // The complete stop bit has been transmitted.
            tx   <= 1'b1;
            busy <= 1'b0;
        end
        else begin
            tx         <= frame[1];
            frame      <= {1'b1, frame[9:1]};
            bit_index  <= bit_index + 4'd1;
            baud_count <= CLKS_PER_BIT - 1;
        end
    end

endmodule