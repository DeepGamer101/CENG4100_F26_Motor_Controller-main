`timescale 1ns/1ps

// M5 - Integrated Single-Cycle RV32I Core
// Connects the tested PC, decoder, ALU, register file,
// and immediate-generator modules.
//
// Memory and peripherals connect through top.v.

module datapath (
    input  wire        clk,
    input  wire        rst,

    // Instruction fetch
    output wire [31:0] pc,
    input  wire [31:0] instr,

    // Data memory / MMIO interface
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [3:0]  mem_byte_enable,
    output wire        mem_write,
    output wire        mem_read,
    input  wire [31:0] mem_rdata,

    // D8/D9 fault reporting and halt control
    output wire        illegal,     // unsupported opcode (incl. ECALL/EBREAK)
    output wire        misaligned,  // load/store address not naturally aligned
    output wire        load_op,     // this instruction is a load (ungated)
    output wire        store_op,    // this instruction is a store (ungated)
    input  wire        stall        // 1 = halted or faulting: change no state
);

    wire [4:0] rs1;
    wire [4:0] rs2;
    wire [4:0] rd;

    assign rs1 = instr[19:15];
    assign rs2 = instr[24:20];
    assign rd  = instr[11:7];

    wire [6:0] opcode;
    wire [2:0] funct3;
    wire [6:0] funct7;

    assign opcode = instr[6:0];
    assign funct3 = instr[14:12];
    assign funct7 = instr[31:25];

    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm;

    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] alu_result;
    wire [3:0]  alu_op;

    wire reg_write;
    wire decoded_mem_write;
    wire alu_src_imm;
    wire alu_a_pc;
    wire [1:0] result_src;
    wire branch;
    wire jal;
    wire jalr;

    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] writeback_data;

    reg branch_taken;
    reg [31:0] load_result;
    reg [3:0] store_enable;

    wire [7:0] selected_byte;
    wire [15:0] selected_half;

    // --------------------------------------------------------
    // Program counter
    // --------------------------------------------------------

    // D9: a halted or faulting instruction keeps the PC where it is.
    wire [31:0] pc_next_final;
    assign pc_next_final = stall ? pc : pc_next;

    pc_reg u_pc_reg (
        .clk(clk),
        .rst(rst),
        .pc_next(pc_next_final),
        .pc(pc)
    );

    assign pc_plus4 = pc + 32'd4;

    // --------------------------------------------------------
    // Instruction decoders
    // --------------------------------------------------------

    main_decoder u_main_decoder (
        .opcode(opcode),
        .reg_write(reg_write),
        .mem_write(decoded_mem_write),
        .alu_src_imm(alu_src_imm),
        .alu_a_pc(alu_a_pc),
        .result_src(result_src),
        .branch(branch),
        .jal(jal),
        .jalr(jalr),
        .illegal(illegal)
    );

    alu_decoder u_alu_decoder (
        .opcode(opcode),
        .funct3(funct3),
        .funct7(funct7),
        .alu_op(alu_op)
    );

    imm_gen u_imm_gen (
        .instr(instr),
        .imm(imm)
    );

    // --------------------------------------------------------
    // Register file
    // --------------------------------------------------------

    regfile u_regfile (
        .clk(clk),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .reg_write(reg_write && !rst && !illegal && !stall),
        .write_data(writeback_data),
        .rs1_data(rs1_data),
        .rs2_data(rs2_data)
    );

    // --------------------------------------------------------
    // ALU operand selection
    // --------------------------------------------------------

    assign alu_a = alu_a_pc ? pc : rs1_data;
    assign alu_b = alu_src_imm ? imm : rs2_data;

    alu u_alu (
        .a(alu_a),
        .b(alu_b),
        .alu_op(alu_op),
        .result(alu_result)
    );

    // --------------------------------------------------------
    // Branch comparisons
    // --------------------------------------------------------

    always @(*) begin
        branch_taken = 1'b0;

        case (funct3)
            3'b000: branch_taken = (rs1_data == rs2_data);
            3'b001: branch_taken = (rs1_data != rs2_data);
            3'b100: branch_taken =
                ($signed(rs1_data) < $signed(rs2_data));
            3'b101: branch_taken =
                ($signed(rs1_data) >= $signed(rs2_data));
            3'b110: branch_taken = (rs1_data < rs2_data);
            3'b111: branch_taken = (rs1_data >= rs2_data);
            default: branch_taken = 1'b0;
        endcase
    end

    next_pc u_next_pc (
        .pc(pc),
        .rs1_data(rs1_data),
        .imm(imm),
        .branch(branch),
        .branch_taken(branch_taken),
        .jal(jal),
        .jalr(jalr),
        .pc_next(pc_next)
    );

    // --------------------------------------------------------
    // Data memory address and stores
    // --------------------------------------------------------

    assign mem_addr = alu_result;

    // Align store data into selected byte lanes.
    assign mem_wdata = rs2_data << (8 * mem_addr[1:0]);

    always @(*) begin
        store_enable = 4'b0000;

        case (funct3)
            // SB
            3'b000:
                store_enable = 4'b0001 << mem_addr[1:0];

            // SH (aligned only)
            3'b001:
                if (mem_addr[0] == 1'b0)
                    store_enable = 4'b0011 << mem_addr[1:0];

            // SW (aligned only)
            3'b010:
                if (mem_addr[1:0] == 2'b00)
                    store_enable = 4'b1111;

            default:
                store_enable = 4'b0000;
        endcase
    end

    // D8: natural alignment check (halfword: addr[0]=0, word: addr[1:0]=0)
    assign load_op  = (opcode == 7'b0000011);
    assign store_op = decoded_mem_write;

    assign misaligned =
        (load_op || store_op) &&
        (((funct3[1:0] == 2'b01) && mem_addr[0]) ||
         ((funct3[1:0] == 2'b10) && (mem_addr[1:0] != 2'b00)));

    assign mem_byte_enable =
        (store_op && !rst && !illegal && !stall)
        ? store_enable : 4'b0000;

    assign mem_write =
        store_op && !rst && !illegal && !stall &&
        (|store_enable);

    assign mem_read = load_op && !rst && !stall;

    // --------------------------------------------------------
    // Data memory loads
    // --------------------------------------------------------

    assign selected_byte =
        (mem_rdata >> (8 * mem_addr[1:0])) & 8'hFF;

    assign selected_half =
        (mem_rdata >> (8 * mem_addr[1:0])) & 16'hFFFF;

    always @(*) begin
        load_result = 32'd0;

        case (funct3)
            3'b000: load_result =
                {{24{selected_byte[7]}}, selected_byte};

            3'b001: load_result =
                {{16{selected_half[15]}}, selected_half};

            3'b010: load_result = mem_rdata;

            3'b100: load_result =
                {24'd0, selected_byte};

            3'b101: load_result =
                {16'd0, selected_half};

            default: load_result = 32'd0;
        endcase
    end

    // --------------------------------------------------------
    // Register writeback
    // --------------------------------------------------------

    assign writeback_data =
        (result_src == 2'b00) ? alu_result :
        (result_src == 2'b01) ? load_result :
        (result_src == 2'b10) ? pc_plus4 :
        (result_src == 2'b11) ? imm :
                                32'd0;

endmodule
