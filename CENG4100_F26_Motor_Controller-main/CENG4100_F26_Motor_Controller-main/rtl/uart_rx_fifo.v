`timescale 1ns/1ps

// D14: 16-byte UART receive FIFO.
// push stores a received byte; pop removes the oldest byte.
// If full without a simultaneous pop, discard the incoming byte
// and pulse overflow for one clock.

module uart_rx_fifo (
    input  wire       clk,
    input  wire       rst,
    input  wire       push,
    input  wire [7:0] push_data,
    input  wire       pop,

    output wire [7:0] front_data,
    output wire       empty,
    output wire       full,
    output reg  [4:0] count,
    output reg        overflow
);

    (* ram_style = "distributed" *) reg [7:0] storage [0:15];

    reg [3:0] write_ptr;
    reg [3:0] read_ptr;

    wire take_pop;
    wire take_push;

    assign empty = (count == 5'd0);
    assign full  = (count == 5'd16);

    assign take_pop  = pop && !empty;
    assign take_push = push && (!full || take_pop);

    // The CPU reads the current front byte before the pop edge.
    assign front_data = empty ? 8'h00 : storage[read_ptr];

    always @(posedge clk) begin
        if (rst) begin
            write_ptr <= 4'd0;
            read_ptr  <= 4'd0;
            count     <= 5'd0;
            overflow  <= 1'b0;
        end
        else begin
            overflow <= push && !take_push;

            if (take_push) begin
                storage[write_ptr] <= push_data;
                write_ptr <= write_ptr + 4'd1;
            end

            if (take_pop)
                read_ptr <= read_ptr + 4'd1;

            case ({take_push, take_pop})
                2'b10: count <= count + 5'd1;
                2'b01: count <= count - 5'd1;
                default: count <= count;
            endcase
        end
    end

endmodule