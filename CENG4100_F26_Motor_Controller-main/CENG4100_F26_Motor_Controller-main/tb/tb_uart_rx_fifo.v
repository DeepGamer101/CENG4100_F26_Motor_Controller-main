`timescale 1ns/1ps

module tb_uart_rx_fifo;

    reg clk;
    reg rst;
    reg push;
    reg [7:0] push_data;
    reg pop;

    wire [7:0] front_data;
    wire empty;
    wire full;
    wire [4:0] count;
    wire overflow;

    integer checks;
    integer errors;
    integer i;

    uart_rx_fifo dut (
        .clk(clk),
        .rst(rst),
        .push(push),
        .push_data(push_data),
        .pop(pop),
        .front_data(front_data),
        .empty(empty),
        .full(full),
        .count(count),
        .overflow(overflow)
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

    task cycle;
        input push_request;
        input pop_request;
        input [7:0] value;
        begin
            @(negedge clk);
            push = push_request;
            pop = pop_request;
            push_data = value;

            @(posedge clk);
            #1;

            @(negedge clk);
            push = 0;
            pop = 0;
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        push = 0;
        pop = 0;
        push_data = 0;
        checks = 0;
        errors = 0;

        repeat (2) @(negedge clk);
        check32("reset_count", {27'b0, count}, 32'd0);
        check32("reset_empty", {31'b0, empty}, 32'd1);
        check32("reset_full", {31'b0, full}, 32'd0);
        check32("reset_front", {24'b0, front_data}, 32'd0);
        check32("reset_overflow", {31'b0, overflow}, 32'd0);
        rst = 0;

        // Fill all 16 entries with bytes 0x40 through 0x4F.
        for (i = 0; i < 16; i = i + 1) begin
            cycle(1'b1, 1'b0, 8'h40 + i);
            check32("fill_count", {27'b0, count}, i + 1);
            check32("oldest_retained", {24'b0, front_data},
                    32'h00000040);
        end

        check32("full_at_16", {31'b0, full}, 32'd1);
        check32("not_empty_when_full", {31'b0, empty}, 32'd0);

        // An extra byte must be dropped.
        cycle(1'b1, 1'b0, 8'hEE);
        check32("overflow_asserted", {31'b0, overflow}, 32'd1);
        check32("overflow_count", {27'b0, count}, 32'd16);
        check32("overflow_keeps_front", {24'b0, front_data},
                32'h00000040);

        cycle(1'b0, 1'b0, 8'h00);
        check32("overflow_clears", {31'b0, overflow}, 32'd0);

        // At full capacity, a pop makes room for a simultaneous push.
        cycle(1'b1, 1'b1, 8'hA5);
        check32("full_exchange_count", {27'b0, count}, 32'd16);
        check32("full_exchange_front", {24'b0, front_data},
                32'h00000041);
        check32("full_exchange_no_overflow", {31'b0, overflow},
                32'd0);

        // Remaining original bytes must emerge in order.
        for (i = 0; i < 15; i = i + 1) begin
            check32("drain_order", {24'b0, front_data},
                    32'h00000041 + i);
            cycle(1'b0, 1'b1, 8'h00);
            check32("drain_count", {27'b0, count}, 15 - i);
        end

        check32("replacement_byte", {24'b0, front_data},
                32'h000000A5);
        cycle(1'b0, 1'b1, 8'h00);

        check32("drained_empty", {31'b0, empty}, 32'd1);
        check32("drained_count", {27'b0, count}, 32'd0);
        check32("drained_front_zero", {24'b0, front_data}, 32'd0);
        check32("drained_not_full", {31'b0, full}, 32'd0);

        // Popping an empty FIFO must not underflow.
        cycle(1'b0, 1'b1, 8'h00);
        check32("empty_pop_count", {27'b0, count}, 32'd0);

        // When empty, simultaneous push/pop retains the new byte.
        cycle(1'b1, 1'b1, 8'h3C);
        check32("empty_exchange_count", {27'b0, count}, 32'd1);
        check32("empty_exchange_data", {24'b0, front_data},
                32'h0000003C);
        check32("empty_exchange_not_empty", {31'b0, empty}, 32'd0);

        // Reset discards queued data and takes priority over push/pop.
        @(negedge clk);
        rst = 1;
        push = 1;
        pop = 1;
        push_data = 8'hFF;

        @(negedge clk);
        check32("reset_priority_count", {27'b0, count}, 32'd0);
        check32("reset_priority_empty", {31'b0, empty}, 32'd1);
        check32("reset_priority_front", {24'b0, front_data}, 32'd0);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED (%0d errors)", errors);

        $finish;
    end

    initial begin
        #10000;
        $display("FAIL timeout");
        $finish;
    end

    `ifdef DUMP
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_uart_rx_fifo);
    end
    `endif

endmodule