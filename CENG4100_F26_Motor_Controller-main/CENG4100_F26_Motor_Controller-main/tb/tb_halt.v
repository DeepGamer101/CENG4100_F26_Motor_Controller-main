`timescale 1ns/1ps

// D8/D9: halt-and-show system testbench.
// Loads tiny hand-assembled programs straight into instruction memory
// and checks that each fault halts the CPU with the right code and PC,
// changes no state, and that legal accesses do NOT halt.
//
// Fault codes (rtl/top.v): 1 illegal/ECALL/EBREAK, 2 misaligned,
// 3 unmapped address. When halted, LED[15:12] = code, LED[11:0] = PC.

module tb_halt;
    integer errors = 0;
    integer checks = 0;

    reg         clk  = 1'b0;
    reg         btnC = 1'b1;
    reg  [15:0] sw   = 16'h0000;
    wire [15:0] led;
    wire [6:0]  seg;
    wire        dp;
    wire [3:0]  an;
    wire        RsTx;

    top dut (
        .clk(clk), .btnC(btnC), .btnU(1'b0), .btnL(1'b0), .btnR(1'b0), .btnD(1'b0),
        .sw(sw), .led(led), .seg(seg), .dp(dp), .an(an), .RsRx(1'b1), .RsTx(RsTx)
    );

    always #5 clk = ~clk;

`ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_halt);
    end
`endif

    // Encodings (RV32I)
    localparam [31:0] NOP        = 32'h00000013; // addi x0,x0,0
    localparam [31:0] SPIN       = 32'h0000006F; // jal  x0,0
    localparam [31:0] ADDI_X1_5  = 32'h00500093; // addi x1,x0,5
    localparam [31:0] ADDI_X5_7F = 32'h07F00293; // addi x5,x0,0x7F
    localparam [31:0] ECALL      = 32'h00000073;
    localparam [31:0] EBREAK     = 32'h00100073;
    localparam [31:0] LUI_X2_4   = 32'h00004137; // lui  x2,0x4   -> 0x4000
    localparam [31:0] LUI_X4_8   = 32'h00008237; // lui  x4,0x8   -> 0x8000
    localparam [31:0] LW_X3_1    = 32'h00112183; // lw   x3,1(x2)
    localparam [31:0] LW_X3_2    = 32'h00212183; // lw   x3,2(x2)
    localparam [31:0] LH_X3_1    = 32'h00111183; // lh   x3,1(x2)
    localparam [31:0] SH_X2_1    = 32'h002110A3; // sh   x2,1(x2)
    localparam [31:0] LW_X3_0X0  = 32'h00002183; // lw   x3,0(x0)  (IMEM: not data)
    localparam [31:0] SW_X4_0X4  = 32'h00422023; // sw   x4,0(x4)  (0x8000 reserved)
    localparam [31:0] SW_X2_0X2  = 32'h00212023; // sw   x2,0(x2)
    localparam [31:0] LW_X3_0X2  = 32'h00012183; // lw   x3,0(x2)
    localparam [31:0] SB_X5_1X2  = 32'h005100A3; // sb   x5,1(x2)

    task check32(input [255:0] name, input [31:0] got, input [31:0] expected);
        begin
            checks = checks + 1;
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got 0x%08h, expected 0x%08h", name, got, expected);
            end
        end
    endtask

    integer i;

    // Fill IMEM with a spin loop, then place up to 6 instructions at 0x0.
    task load(input [31:0] i0, input [31:0] i1, input [31:0] i2,
              input [31:0] i3, input [31:0] i4, input [31:0] i5);
        begin
            for (i = 0; i < 1024; i = i + 1)
                dut.u_imem.mem[i] = SPIN;
            dut.u_imem.mem[0] = i0; dut.u_imem.mem[1] = i1;
            dut.u_imem.mem[2] = i2; dut.u_imem.mem[3] = i3;
            dut.u_imem.mem[4] = i4; dut.u_imem.mem[5] = i5;
            for (i = 1; i < 32; i = i + 1)
                dut.u_core.u_datapath.u_regfile.registers[i] = 32'd0;
            dut.u_dmem.mem[0] = 32'h11223344;
        end
    endtask

    task run(input integer cycles);
        begin
            @(negedge clk); btnC = 1'b1;
            repeat (3) @(negedge clk);
            btnC = 1'b0;
            repeat (cycles) @(negedge clk);
        end
    endtask

    task expect_halt(input [255:0] name, input [3:0] code, input [31:0] pc);
        begin
            check32({name, ": halted"},       dut.halted, 1);
            check32({name, ": fault code"},   dut.fault_code, code);
            check32({name, ": fault PC"},     dut.fault_pc, pc);
            check32({name, ": PC frozen"},    dut.pc, pc);
            check32({name, ": LED shows it"}, led, {code, pc[11:0]});
            check32({name, ": display shows E00c"}, dut.display_value, {4'hE, 8'h00, code});
        end
    endtask

    initial begin
        // 1. ECALL halts with code 1; the instruction after it never runs.
        load(NOP, NOP, ECALL, ADDI_X1_5, NOP, NOP);
        run(20);
        expect_halt("ecall", 4'd1, 32'h8);
        check32("ecall: x1 not written", dut.u_core.u_datapath.u_regfile.registers[1], 0);

        // 2. EBREAK halts with code 1.
        load(EBREAK, NOP, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("ebreak", 4'd1, 32'h0);

        // 3. Misaligned word load halts with code 2; x3 not written.
        load(LUI_X2_4, LW_X3_1, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("lw +1", 4'd2, 32'h4);
        check32("lw +1: x3 not written", dut.u_core.u_datapath.u_regfile.registers[3], 0);

        // 4. Word load at +2 is also misaligned.
        load(LUI_X2_4, LW_X3_2, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("lw +2", 4'd2, 32'h4);

        // 5. Halfword load at an odd address.
        load(LUI_X2_4, LH_X3_1, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("lh +1", 4'd2, 32'h4);

        // 6. Misaligned halfword store halts and does NOT write memory.
        load(LUI_X2_4, SH_X2_1, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("sh +1", 4'd2, 32'h4);
        check32("sh +1: memory unchanged", dut.u_dmem.mem[0], 32'h11223344);

        // 7. Load from instruction memory (Harvard: not data) -> code 3.
        load(LW_X3_0X0, NOP, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("lw from IMEM", 4'd3, 32'h0);

        // 8. Store to reserved 0x8000 -> code 3.
        load(LUI_X4_8, SW_X4_0X4, NOP, NOP, NOP, NOP);
        run(20);
        expect_halt("sw to 0x8000", 4'd3, 32'h4);

        // 9. Legal accesses do not halt: aligned sw/lw and a byte store
        //    at an odd address, then ECALL ends the program at 0x14.
        load(LUI_X2_4, SW_X2_0X2, LW_X3_0X2, ADDI_X5_7F, SB_X5_1X2, ECALL);
        run(30);
        expect_halt("legal run", 4'd1, 32'h14);
        check32("legal: lw got sw data", dut.u_core.u_datapath.u_regfile.registers[3], 32'h4000);
        check32("legal: sb updated byte 1", dut.u_dmem.mem[0], 32'h00007F00);

        // 10. Reset clears the halt.
        @(negedge clk); btnC = 1'b1;
        repeat (2) @(negedge clk);
        check32("reset clears halt", dut.halted, 0);
        btnC = 1'b0;

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("%0d of %0d CHECKS FAILED", errors, checks);
        $finish;
    end
endmodule