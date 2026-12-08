`timescale 1ns/1ps

module tb_uart_tx;

    reg clk;
    reg rst;
    reg start;
    reg [7:0] data;
    wire tx;
    wire busy;

    integer checks;
    integer errors;

    // 100 MHz / 115200 baud, rounded = 868 clocks per bit.
    localparam integer BIT_CLOCKS = 868;

    uart_tx #(
        .CLK_HZ(100000000),
        .BAUD(115200)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .data(data),
        .tx(tx),
        .busy(busy)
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

    task send_and_check;
        input [7:0] value;
        reg [9:0] expected_frame;
        integer bit_number;
        begin
            expected_frame = {1'b1, value, 1'b0};
            $display("Checking UART byte 0x%02h", value);

            @(negedge clk);
            data = value;
            start = 1;

            @(posedge clk);
            #1;
            start = 0;

            // Changing the input must not change the captured byte.
            data = ~value;

            for (bit_number = 0; bit_number < 10;
                 bit_number = bit_number + 1) begin

                check32("bit_start", {31'b0, tx},
                        {31'b0, expected_frame[bit_number]});

                // Check that the bit lasts the full 868 clocks.
                repeat (BIT_CLOCKS - 1) @(posedge clk);
                #1;

                check32("bit_end", {31'b0, tx},
                        {31'b0, expected_frame[bit_number]});

                check32("busy_during_frame", {31'b0, busy},
                        32'h00000001);

                @(posedge clk);
                #1;
            end

            check32("busy_after_frame", {31'b0, busy},
                    32'h00000000);
            check32("idle_after_frame", {31'b0, tx},
                    32'h00000001);
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        start = 0;
        data = 0;
        checks = 0;
        errors = 0;

        @(posedge clk);
        #1;
        check32("reset_idle", {31'b0, tx}, 32'h00000001);
        check32("reset_not_busy", {31'b0, busy}, 32'h00000000);

        @(negedge clk);
        rst = 0;

        // Zero, all ones, and a mixed pattern.
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'hA5);

        // Reset must stop an active transmission.
        @(negedge clk);
        data = 8'h55;
        start = 1;

        @(posedge clk);
        #1;
        start = 0;

        @(negedge clk);
        rst = 1;

        @(posedge clk);
        #1;
        check32("reset_midframe_idle", {31'b0, tx},
                32'h00000001);
        check32("reset_midframe_busy", {31'b0, busy},
                32'h00000000);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED (%0d errors)", errors);

        $finish;
    end

    // Prevent a broken testbench from running forever.
    initial begin
        #1000000;
        $display("FAIL timeout");
        $finish;
    end

    `ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_uart_tx);
    end
    `endif

endmodule