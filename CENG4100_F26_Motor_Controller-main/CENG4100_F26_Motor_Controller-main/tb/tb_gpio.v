`timescale 1ns/1ps

module tb_gpio;

    reg clk;
    reg rst;
    reg write_enable;
    reg [3:0] reg_addr;
    reg [31:0] write_data;
    reg [15:0] switches;
    reg [4:0] buttons;

    wire [31:0] read_data;
    wire [15:0] led_value;
    wire [15:0] seg_value;

    integer checks;
    integer errors;

    gpio dut (
        .clk(clk),
        .rst(rst),
        .write_enable(write_enable),
        .reg_addr(reg_addr),
        .write_data(write_data),
        .switches(switches),
        .buttons(buttons),
        .read_data(read_data),
        .led_value(led_value),
        .seg_value(seg_value)
    );

    always #5 clk = ~clk;

    task check32;
        input [255:0] name;
        input [31:0] actual;
        input [31:0] expected;
        begin
            checks = checks + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s: got 0x%08h, expected 0x%08h",
                         name, actual, expected);
            end
        end
    endtask

    task write_reg;
        input [3:0] address;
        input [31:0] value;
        begin
            @(negedge clk);
            reg_addr = address;
            write_data = value;
            write_enable = 1;

            @(posedge clk);
            #1;

            @(negedge clk);
            write_enable = 0;
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        write_enable = 0;
        reg_addr = 0;
        write_data = 0;
        switches = 0;
        buttons = 0;
        checks = 0;
        errors = 0;

        @(posedge clk);
        #1;
        check32("reset_led", {16'b0, led_value}, 32'h00000000);
        check32("reset_seg", {16'b0, seg_value}, 32'h00000000);

        @(negedge clk);
        rst = 0;

        write_reg(4'h0, 32'hDEADBEEF);
        check32("led_low16", {16'b0, led_value}, 32'h0000BEEF);
        #1;
        check32("led_readback", read_data, 32'h0000BEEF);

        write_reg(4'hC, 32'hCAFE1234);
        check32("seg_low16", {16'b0, seg_value}, 32'h00001234);
        #1;
        check32("seg_readback", read_data, 32'h00001234);
        check32("led_retained", {16'b0, led_value}, 32'h0000BEEF);

        reg_addr = 4'h4;
        switches = 16'hA55A;
        #1;
        check32("switch_read", read_data, 32'h0000A55A);

        switches = 16'h5AA5;
        #1;
        check32("switch_live", read_data, 32'h00005AA5);

        reg_addr = 4'h8;
        buttons = 5'b10101;
        #1;
        check32("button_read", read_data, 32'h00000015);

        buttons = 5'b01010;
        #1;
        check32("button_live", read_data, 32'h0000000A);

        // Writing read-only registers must not alter outputs.
        write_reg(4'h4, 32'hFFFFFFFF);
        #1;
        check32("switch_write_ignored", read_data, 32'h00005AA5);

        write_reg(4'h8, 32'hFFFFFFFF);
        #1;
        check32("button_write_ignored", read_data, 32'h0000000A);
        check32("led_after_ro_write", {16'b0, led_value}, 32'h0000BEEF);
        check32("seg_after_ro_write", {16'b0, seg_value}, 32'h00001234);

        // Write enable low must prevent changes.
        @(negedge clk);
        reg_addr = 4'h0;
        write_data = 32'hFFFFFFFF;
        write_enable = 0;
        @(posedge clk);
        #1;
        check32("write_disabled", {16'b0, led_value}, 32'h0000BEEF);

        // Reset has priority over a simultaneous write.
        @(negedge clk);
        rst = 1;
        write_enable = 1;
        @(posedge clk);
        #1;
        check32("reset_priority_led", {16'b0, led_value}, 32'h00000000);
        check32("reset_priority_seg", {16'b0, seg_value}, 32'h00000000);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED (%0d errors)", errors);

        $finish;
    end

    `ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_gpio);
    end
    `endif

endmodule