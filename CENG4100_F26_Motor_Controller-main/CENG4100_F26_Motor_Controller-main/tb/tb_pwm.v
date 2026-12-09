`timescale 1ns/1ps

// D14: PWM unit testbench.
// Expected values come from docs/memory_map.md:
//   counter runs 0 .. period-1, output high while count < duty.

module tb_pwm;
    integer errors = 0;
    integer checks = 0;

`ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_pwm);
    end
`endif

    reg         clk = 1'b0;
    reg         rst = 1'b1;
    reg         write_enable = 1'b0;
    reg  [3:0]  reg_addr = 4'h0;
    reg  [31:0] write_data = 32'd0;
    wire [31:0] read_data;
    wire        pwm_out;
    wire        enabled;

    pwm dut (
        .clk(clk), .rst(rst),
        .write_enable(write_enable), .reg_addr(reg_addr),
        .write_data(write_data), .read_data(read_data),
        .pwm_out(pwm_out), .enabled(enabled)
    );

    always #5 clk = ~clk;

    task check32(input [255:0] name, input [31:0] got, input [31:0] expected);
        begin
            checks = checks + 1;
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got %0d, expected %0d", name, got, expected);
            end
        end
    endtask

    task write_reg(input [3:0] a, input [31:0] d);
        begin
            @(negedge clk);
            reg_addr = a; write_data = d; write_enable = 1'b1;
            @(negedge clk);
            write_enable = 1'b0;
        end
    endtask

    task read_reg(input [3:0] a, output [31:0] d);
        begin
            @(negedge clk);
            reg_addr = a; #1;
            d = read_data;
        end
    endtask

    // Count high cycles over n clocks
    task count_high(input integer n, output integer highs);
        integer i;
        begin
            highs = 0;
            for (i = 0; i < n; i = i + 1) begin
                @(negedge clk);
                if (pwm_out) highs = highs + 1;
            end
        end
    endtask

    reg [31:0] r;
    integer highs;

    initial begin
        repeat (2) @(negedge clk);
        rst = 1'b0;

        // Reset values
        read_reg(4'h0, r); check32("reset PERIOD", r, 0);
        read_reg(4'h4, r); check32("reset DUTY",   r, 0);
        read_reg(4'h8, r); check32("reset CTRL",   r, 0);
        check32("reset output low", pwm_out, 0);

        // Register readback (upper bits ignored)
        write_reg(4'h0, 32'hABCD_000A);
        write_reg(4'h4, 32'd3);
        read_reg(4'h0, r); check32("PERIOD readback", r, 10);
        read_reg(4'h4, r); check32("DUTY readback",   r, 3);

        // Disabled: output stays low
        count_high(30, highs); check32("disabled -> 0 high", highs, 0);

        // Enable: 3 of every 10 cycles high
        write_reg(4'h8, 32'd1);
        read_reg(4'h8, r); check32("CTRL readback", r, 1);
        check32("enabled flag", enabled, 1);
        count_high(100, highs); check32("duty 3/10 over 100", highs, 30);

        // Duty 0: always low
        write_reg(4'h4, 32'd0);
        count_high(50, highs); check32("duty 0 -> 0 high", highs, 0);

        // Duty = period: always high
        write_reg(4'h4, 32'd10);
        count_high(50, highs); check32("duty=period -> all high", highs, 50);

        // Duty > period: always high
        write_reg(4'h4, 32'd200);
        count_high(50, highs); check32("duty>period -> all high", highs, 50);

        // Period 0 with nonzero duty: counter held at 0, output high
        write_reg(4'h0, 32'd0);
        write_reg(4'h4, 32'd1);
        count_high(20, highs); check32("period 0, duty 1 -> high", highs, 20);

        // Disable again
        write_reg(4'h8, 32'd0);
        count_high(20, highs); check32("disabled again -> 0 high", highs, 0);

        // Unused offset reads 0 and writes do nothing
        write_reg(4'hC, 32'hFFFF_FFFF);
        read_reg(4'hC, r); check32("unused offset reads 0", r, 0);
        read_reg(4'h8, r); check32("CTRL unchanged", r, 0);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("%0d of %0d CHECKS FAILED", errors, checks);
        $finish;
    end
endmodule