`timescale 1ns/1ps

// D14: Polling UART receiver.
// Receives 8 data bits, least significant bit first.
// valid pulses for one clock when a complete byte is received.
// Bytes with an invalid stop bit are discarded.

module uart_rx #(
    parameter integer CLK_HZ = 100000000,
    parameter integer BAUD   = 115200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] data,
    output reg        valid
);

    localparam integer CLKS_PER_BIT =
        (CLK_HZ + BAUD / 2) / BAUD;

    localparam [1:0] IDLE      = 2'd0,
                     START_BIT = 2'd1,
                     DATA_BITS = 2'd2,
                     STOP_BIT  = 2'd3;

    // Synchronize the external serial input to the CPU clock.
    (* ASYNC_REG = "TRUE" *) reg rx_meta;
    (* ASYNC_REG = "TRUE" *) reg rx_sync;

    reg [1:0] state;
    reg [31:0] baud_count;
    reg [2:0] bit_index;
    reg [7:0] shift_data;

    always @(posedge clk) begin
        if (rst) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end
        else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state      <= IDLE;
            baud_count <= 32'd0;
            bit_index  <= 3'd0;
            shift_data <= 8'd0;
            data       <= 8'd0;
            valid      <= 1'b0;
        end
        else begin
            valid <= 1'b0;

            case (state)
                IDLE: begin
                    if (!rx_sync) begin
                        baud_count <= (CLKS_PER_BIT / 2) - 1;
                        state <= START_BIT;
                    end
                end

                START_BIT: begin
                    if (baud_count != 0)
                        baud_count <= baud_count - 32'd1;
                    else if (!rx_sync) begin
                        // Confirm the start bit near its midpoint.
                        baud_count <= CLKS_PER_BIT - 1;
                        bit_index <= 3'd0;
                        state <= DATA_BITS;
                    end
                    else begin
                        // Ignore a short low pulse.
                        state <= IDLE;
                    end
                end

                DATA_BITS: begin
                    if (baud_count != 0)
                        baud_count <= baud_count - 32'd1;
                    else begin
                        shift_data[bit_index] <= rx_sync;
                        baud_count <= CLKS_PER_BIT - 1;

                        if (bit_index == 3'd7)
                            state <= STOP_BIT;
                        else
                            bit_index <= bit_index + 3'd1;
                    end
                end

                STOP_BIT: begin
                    if (baud_count != 0)
                        baud_count <= baud_count - 32'd1;
                    else begin
                        if (rx_sync) begin
                            data <= shift_data;
                            valid <= 1'b1;
                        end
                        state <= IDLE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule