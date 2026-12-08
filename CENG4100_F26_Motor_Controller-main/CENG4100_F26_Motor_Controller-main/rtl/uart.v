`timescale 1ns/1ps

// D14: Polling UART peripheral with a 16-byte receive FIFO.
// reg_addr is the byte offset within the UART peripheral.
// The system decoder must qualify read_enable and write_enable.

module uart #(
    parameter integer CLK_HZ = 100000000,
    parameter integer BAUD   = 115200
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        write_enable,
    input  wire        read_enable,
    input  wire [3:0]  reg_addr,
    input  wire [31:0] write_data,
    output reg  [31:0] read_data,

    input  wire        rx,
    output wire        tx,
    output wire        rx_overflow
);

    wire tx_busy;
    wire tx_start;

    wire [7:0] received_data;
    wire received_valid;

    wire [7:0] fifo_front;
    wire fifo_empty;
    wire fifo_pop;

    // Writes while TX is busy are ignored.
    // Software must poll STATUS before writing TX.
    assign tx_start =
        write_enable && (reg_addr == 4'h0) &&
        !tx_busy && !rst;

    // Reading RX consumes exactly one queued byte.
    assign fifo_pop =
        read_enable && (reg_addr == 4'h8) && !rst;

    uart_tx #(
        .CLK_HZ(CLK_HZ),
        .BAUD(BAUD)
    ) u_tx (
        .clk(clk),
        .rst(rst),
        .start(tx_start),
        .data(write_data[7:0]),
        .tx(tx),
        .busy(tx_busy)
    );

    uart_rx #(
        .CLK_HZ(CLK_HZ),
        .BAUD(BAUD)
    ) u_rx (
        .clk(clk),
        .rst(rst),
        .rx(rx),
        .data(received_data),
        .valid(received_valid)
    );

    uart_rx_fifo u_rx_fifo (
        .clk(clk),
        .rst(rst),
        .push(received_valid),
        .push_data(received_data),
        .pop(fifo_pop),
        .front_data(fifo_front),
        .empty(fifo_empty),
        .full(),
        .count(),
        .overflow(rx_overflow)
    );

    always @(*) begin
        case (reg_addr)
            // STATUS: bit 1 = RX ready, bit 0 = TX busy.
            4'h4: read_data = {30'b0, !fifo_empty, tx_busy};

            // Empty FIFO reads return zero.
            4'h8: read_data = {24'b0, fifo_front};

            default: read_data = 32'h00000000;
        endcase
    end

endmodule