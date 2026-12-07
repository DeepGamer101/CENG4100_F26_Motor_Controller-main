`timescale 1ns/1ps

// M5 - Preliminary RV32I system integration.
// Locked top-level ports are preserved.

module top (
    input  wire        clk,
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnL,
    input  wire        btnR,
    input  wire        btnD,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an,
    input  wire        RsRx,
    output wire        RsTx
);

    wire rst;
    assign rst = btnC;

    wire [31:0] pc;
    wire [31:0] instr;

    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_byte_enable;
    wire        mem_write;
    wire        mem_read;
    wire [31:0] mem_rdata;
    wire        illegal;

    wire [31:0] ram_rdata;

    wire [31:0] tohost_value;
    wire        tohost_done;

    wire dmem_select;
    wire tohost_select;
    wire tohost_we;

    // 0x00004000 - 0x00007FFF
    assign dmem_select =
        (mem_addr[31:14] == 18'd1);

    // TOHOST: 0x1000F000
    assign tohost_select =
        (mem_addr == 32'h1000F000);

    assign tohost_we =
        mem_write && tohost_select && !rst;

    // --------------------------------------------------------
    // CPU core
    // --------------------------------------------------------

    rv32_core u_core (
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

        .illegal(illegal)
    );

    // --------------------------------------------------------
    // Instruction memory: 4 KB
    // --------------------------------------------------------

    imem u_imem (
        .addr(pc),
        .instr(instr)
    );

    // --------------------------------------------------------
    // Data memory: 16 KB
    // --------------------------------------------------------

    dmem u_dmem (
        .clk(clk),
        .addr(mem_addr),
        .write_data(mem_wdata),
        .byte_enable(
            dmem_select ? mem_byte_enable : 4'b0000
        ),
        .read_data(ram_rdata)
    );

    // --------------------------------------------------------
    // Data read multiplexer
    // --------------------------------------------------------

    assign mem_rdata =
        dmem_select ? ram_rdata : 32'd0;

    // --------------------------------------------------------
    // TOHOST test reporting
    // --------------------------------------------------------

    tohost u_tohost (
        .clk(clk),
        .rst(rst),
        .we(tohost_we),
        .wdata(mem_wdata),
        .value(tohost_value),
        .done(tohost_done)
    );

    // --------------------------------------------------------
    // Temporary board outputs
    // --------------------------------------------------------

    assign led  = tohost_done
                ? tohost_value[15:0]
                : 16'h0000;

    assign seg  = 7'h7F;
    assign dp   = 1'b1;
    assign an   = 4'hF;

    // UART remains idle until peripheral integration.
    assign RsTx = 1'b1;

endmodule