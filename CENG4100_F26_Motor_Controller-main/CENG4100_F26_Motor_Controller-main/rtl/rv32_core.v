`timescale 1ns/1ps

// M5 - RV32I Core Wrapper
// The integrated single-cycle datapath is implemented
// in datapath.v.

module rv32_core (
    input  wire        clk,
    input  wire        rst,

    output wire [31:0] pc,
    input  wire [31:0] instr,

    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [3:0]  mem_byte_enable,
    output wire        mem_write,
    output wire        mem_read,
    input  wire [31:0] mem_rdata,

    output wire        illegal,
    output wire        misaligned,
    output wire        load_op,
    output wire        store_op,
    input  wire        stall
);

    datapath u_datapath (
        .clk(clk),
        .rst(rst),

        .pc(pc),
        .instr(instr),

        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_byte_enable(mem_byte_enable),
        .mem_write(mem_write),
        .mem_read(mem_read),
        .mem_rdata(mem_rdata),

        .illegal(illegal),
        .misaligned(misaligned),
        .load_op(load_op),
        .store_op(store_op),
        .stall(stall)
    );

endmodule