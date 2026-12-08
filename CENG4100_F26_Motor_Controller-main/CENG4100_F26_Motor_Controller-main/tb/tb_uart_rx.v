`timescale 1ns/1ps

module tb_uart_rx;

    reg clk;
    reg rst;
    reg rx;
    wire [7:0] data;
    wire valid;

    integer checks;
    integer errors;
    integer received;
    reg previous_valid;
    reg [7:0] expected [0:3];

    localparam integer BIT_CLOCKS = 868;

    uart_rx #(
        .CLK_HZ(100000000),
        .BAUD(115200)
    ) dut (
        .clk(clk),
        .rst(rst),
        .rx(rx),
        .data(data),
        .valid(valid)
    );

    always #5 clk = ~clk;

    task check32;
        input [255:0] name;
        input [31:0] actual;
        input [31:0] wanted;
        begin
            checks = checks + 1;
            if (actual !== wanted) begin
                errors = errors + 1;
                $display("FAIL %0s: got 0x%08h, expected 0x%08h",
                         name, actual, wanted);
            end
        end
    endtask

    // Capture every received byte, including unexpected ones.
    always @(posedge clk) begin
        #1;
        if (rst) begin
            previous_valid = 0;
        end
        else begin
            if (valid) begin
                check32("valid_one_cycle", {31'b0, previous_valid},
                        32'h00000000);

                if (received < 4) begin
                    check32("received_byte", {24'b0, data},
                            {24'b0, expected[received]});
                end
                else begin
                    errors = errors + 1;
                    $display("FAIL unexpected extra byte 0x%02h", data);
                end

                received = received + 1;
            end
            previous_valid = valid;
        end
    end

    // Drive an independent serial source, one bit at a time.
    task send_byte;
        input [7:0] value;
        input stop_value;
        integer bit_number;
        begin
            @(negedge clk);
            rx = 0;
            repeat (BIT_CLOCKS) @(negedge clk);

            for (bit_number = 0; bit_number < 8;
                 bit_number = bit_number + 1) begin
                rx = value[bit_number];
                repeat (BIT_CLOCKS) @(negedge clk);
            end

            rx = stop_value;
            repeat (BIT_CLOCKS) @(negedge clk);
            rx = 1;
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        rx = 1;
        checks = 0;
        errors = 0;
        received = 0;
        previous_valid = 0;

        expected[0] = 8'h00;
        expected[1] = 8'hFF;
        expected[2] = 8'hA5;
        expected[3] = 8'h3C;

        repeat (2) @(negedge clk);
        check32("reset_valid", {31'b0, valid}, 32'h00000000);
        rst = 0;

        repeat (BIT_CLOCKS) @(negedge clk);
        check32("idle_no_bytes", received, 32'h00000000);

        // Send consecutive frames with different data patterns.
        send_byte(8'h00, 1'b1);
        check32("first_byte_count", received, 32'h00000001);

        send_byte(8'hFF, 1'b1);
        check32("second_byte_count", received, 32'h00000002);

        send_byte(8'hA5, 1'b1);
        check32("third_byte_count", received, 32'h00000003);

        // A short low pulse must not become a received byte.
        @(negedge clk);
        rx = 0;
        repeat (BIT_CLOCKS / 4) @(negedge clk);
        rx = 1;
        repeat (12 * BIT_CLOCKS) @(negedge clk);
        check32("false_start_ignored", received, 32'h00000003);

        // A low stop bit must cause the frame to be discarded.
        send_byte(8'h55, 1'b0);
        repeat (12 * BIT_CLOCKS) @(negedge clk);
        check32("bad_stop_ignored", received, 32'h00000003);

        // Reception must work again after the invalid frame.
        send_byte(8'h3C, 1'b1);
        check32("recovery_byte_count", received, 32'h00000004);

        rst = 1;
        repeat (2) @(negedge clk);
        check32("final_reset_valid", {31'b0, valid}, 32'h00000000);
        check32("final_reset_data", {24'b0, data}, 32'h00000000);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED (%0d errors)", errors);

        $finish;
    end

    initial begin
        #2000000;
        $display("FAIL timeout");
        $finish;
    end

    `ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_uart_rx);
    end
    `endif

endmodule