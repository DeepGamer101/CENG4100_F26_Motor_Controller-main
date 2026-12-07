
`timescale 1ns/1ps

module tb_imm_gen;

    reg  [31:0] instr;
    wire [31:0] imm;
    integer checks = 0;
    integer failures = 0;

    imm_gen dut (
        .instr(instr),
        .imm(imm)
    );

    task check;
        input [31:0] instruction;
        input [31:0] expected;
        begin
            instr = instruction;
            #1;
            checks = checks + 1;

            if (imm !== expected) begin
                $display("FAIL: instr=%h expected=%h got=%h",
                         instr, expected, imm);
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        // I-type: ADDI +12 and -1
        check(32'h00C00093, 32'd12);
        check(32'hFFF00093, 32'hFFFFFFFF);

        // Load (I-type): -4
        check(32'hFFC02083, 32'hFFFFFFFC);

        // S-type: store offsets +8 and -4
        check(32'h00112423, 32'd8);
        check(32'hFE112E23, 32'hFFFFFFFC);

        // B-type: branch offsets +8 and -4
        check(32'h00000463, 32'd8);
        check(32'hFE000EE3, 32'hFFFFFFFC);

        // U-type: LUI and AUIPC
        check(32'h123450B7, 32'h12345000);
        check(32'hABCDE117, 32'hABCDE000);

        // J-type: jump offsets +8 and -4
        check(32'h008000EF, 32'd8);
        check(32'hFFDFF0EF, 32'hFFFFFFFC);

        // Unsupported opcode returns zero
        check(32'h00000000, 32'd0);

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d", failures, checks);

        $finish;
    end

endmodule
