`timescale 1ns/1ps

// M5 - Data Memory Testbench
// Tests 16 KB data memory and byte write enables.

module tb_dmem;

    reg clk;
    reg [31:0] addr;
    reg [31:0] write_data;
    reg [3:0]  byte_enable;

    wire [31:0] read_data;

    integer checks;
    integer failures;

    dmem dut (
        .clk(clk),
        .addr(addr),
        .write_data(write_data),
        .byte_enable(byte_enable),
        .read_data(read_data)
    );

    // 10 ns clock period
    always #5 clk = ~clk;

    task check_data;
        input [31:0] expected;
        begin
            #1;
            checks = checks + 1;

            if (read_data !== expected) begin
                $display(
                    "FAIL: addr=%h expected=%h got=%h",
                    addr, expected, read_data
                );
                failures = failures + 1;
            end
        end
    endtask

    task write_word;
        input [31:0] test_addr;
        input [31:0] data;
        input [3:0] enables;
        begin
            @(negedge clk);

            addr = test_addr;
            write_data = data;
            byte_enable = enables;

            @(posedge clk);
            #1;

            byte_enable = 4'b0000;
        end
    endtask

    initial begin
        clk = 0;
        addr = 32'h00004000;
        write_data = 0;
        byte_enable = 0;

        checks = 0;
        failures = 0;

        // Test 1: Full 32-bit word write
        write_word(
            32'h00004000,
            32'h11223344,
            4'b1111
        );
        check_data(32'h11223344);

        // Test 2: Update byte lane 0
        write_word(
            32'h00004000,
            32'h000000AA,
            4'b0001
        );
        check_data(32'h112233AA);

        // Test 3: Update byte lane 1
        write_word(
            32'h00004000,
            32'h0000BB00,
            4'b0010
        );
        check_data(32'h1122BBAA);

        // Test 4: Update byte lane 2
        write_word(
            32'h00004000,
            32'h00CC0000,
            4'b0100
        );
        check_data(32'h11CCBBAA);

        // Test 5: Update byte lane 3
        write_word(
            32'h00004000,
            32'hDD000000,
            4'b1000
        );
        check_data(32'hDDCCBBAA);

        // Test 6: Lower halfword
        write_word(
            32'h00004000,
            32'h00001234,
            4'b0011
        );
        check_data(32'hDDCC1234);

        // Test 7: Upper halfword
        write_word(
            32'h00004000,
            32'h56780000,
            4'b1100
        );
        check_data(32'h56781234);

        // Test 8: All byte enables disabled
        write_word(
            32'h00004000,
            32'hFFFFFFFF,
            4'b0000
        );
        check_data(32'h56781234);

        // Test 9: Last valid memory word
        write_word(
            32'h00007FFC,
            32'hAABBCCDD,
            4'b1111
        );
        check_data(32'hAABBCCDD);

        // Test 10: Out-of-range read
        addr = 32'h00008000;
        byte_enable = 0;
        check_data(32'h00000000);

        // Test 11: Out-of-range write ignored
        write_word(
            32'h00008000,
            32'hFFFFFFFF,
            4'b1111
        );
        check_data(32'h00000000);

        // Test 12: Previous valid value preserved
        addr = 32'h00007FFC;
        check_data(32'hAABBCCDD);

        if (failures == 0)
            $display("ALL TESTS PASSED (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d of %0d",
                     failures, checks);

        $finish;
    end

endmodule