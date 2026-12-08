`timescale 1ns/1ps

module tb_uart;

    reg clk;
    reg rst;
    reg write_enable;
    reg read_enable;
    reg [3:0] reg_addr;
    reg [31:0] write_data;
    wire [31:0] read_data;

    reg rx;
    wire tx;
    wire rx_overflow;

    integer checks;
    integer errors;
    integer tx_frames;

    localparam integer BIT_CLOCKS = 868;
    localparam integer BIT_TIME = 8680;

    uart dut (
        .clk(clk),
        .rst(rst),
        .write_enable(write_enable),
        .read_enable(read_enable),
        .reg_addr(reg_addr),
        .write_data(write_data),
        .read_data(read_data),
        .rx(rx),
        .tx(tx),
        .rx_overflow(rx_overflow)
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

    task check_reg;
        input [3:0] address;
        input [31:0] expected;
        begin
            reg_addr = address;
            #1;
            check32("register_read", read_data, expected);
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
            @(negedge clk);
            write_enable = 0;
        end
    endtask

    task pop_byte;
        input [7:0] expected;
        begin
            @(negedge clk);
            reg_addr = 4'h8;
            read_enable = 1;
            #1;
            check32("rx_byte_before_pop", read_data,
                    {24'b0, expected});

            @(negedge clk);
            read_enable = 0;
        end
    endtask

    task send_rx_byte;
        input [7:0] value;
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

            rx = 1;
            repeat (BIT_CLOCKS) @(negedge clk);
        end
    endtask

    // Independently decode the physical TX waveform.
    initial begin : tx_monitor
        reg [7:0] captured;
        integer bit_number;

        forever begin
            @(negedge tx);
            if (!rst) begin
                #(BIT_TIME / 2);
                check32("tx_start_bit", {31'b0, tx}, 32'd0);

                for (bit_number = 0; bit_number < 8;
                     bit_number = bit_number + 1) begin
                    #(BIT_TIME);
                    captured[bit_number] = tx;
                end

                #(BIT_TIME);
                check32("tx_payload", {24'b0, captured},
                        32'h000000A5);
                check32("tx_stop_bit", {31'b0, tx}, 32'd1);
                tx_frames = tx_frames + 1;
            end
        end
    end

    initial begin
        clk = 0;
        rst = 1;
        write_enable = 0;
        read_enable = 0;
        reg_addr = 0;
        write_data = 0;
        rx = 1;
        checks = 0;
        errors = 0;
        tx_frames = 0;

        repeat (2) @(negedge clk);
        rst = 0;

        check_reg(4'h4, 32'h00000000);
        check_reg(4'h8, 32'h00000000);
        check32("tx_idle", {31'b0, tx}, 32'd1);

        // Queue two received bytes.
        send_rx_byte(8'h12);
        send_rx_byte(8'h34);

        check_reg(4'h4, 32'h00000002);
        check_reg(4'h8, 32'h00000012);

        // Selecting RX without read_enable must not pop it.
        repeat (3) @(negedge clk);
        check_reg(4'h8, 32'h00000012);

        pop_byte(8'h12);
        check_reg(4'h4, 32'h00000002);
        check_reg(4'h8, 32'h00000034);

        pop_byte(8'h34);
        check_reg(4'h4, 32'h00000000);
        check_reg(4'h8, 32'h00000000);

        // An empty read must leave RX ready clear.
        pop_byte(8'h00);
        check_reg(4'h4, 32'h00000000);
        check32("no_rx_overflow", {31'b0, rx_overflow}, 32'd0);

        // Transmit the low byte of the written word.
        write_reg(4'h0, 32'hDEADBEA5);
        check_reg(4'h4, 32'h00000001);

        // A write while busy must not start another frame.
        write_reg(4'h0, 32'h00000055);
        repeat (12 * BIT_CLOCKS) @(negedge clk);

        check_reg(4'h4, 32'h00000000);
        check32("one_tx_frame", tx_frames, 32'd1);
        check32("tx_returns_idle", {31'b0, tx}, 32'd1);

        // Writes to STATUS must not transmit anything.
        write_reg(4'h4, 32'h00000001);
        repeat (BIT_CLOCKS) @(negedge clk);
        check32("status_write_ignored", tx_frames, 32'd1);
        check_reg(4'h4, 32'h00000000);

        // Reset clears queued receive data.
        send_rx_byte(8'h3C);
        check_reg(4'h4, 32'h00000002);

        @(negedge clk);
        rst = 1;
        repeat (2) @(negedge clk);
        rst = 0;

        check_reg(4'h4, 32'h00000000);
        check_reg(4'h8, 32'h00000000);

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
        $dumpvars(0, tb_uart);
    end
    `endif

endmodule