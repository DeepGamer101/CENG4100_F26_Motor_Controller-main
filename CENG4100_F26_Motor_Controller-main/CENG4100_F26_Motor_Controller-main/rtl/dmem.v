`timescale 1ns/1ps

// ============================================================
// M5 - Data Memory (DMEM)
// D2: Harvard architecture
// D3: Distributed LUT RAM
// D4: 16 KB data memory
// D8: Four independent byte-write enables
//
// Base address: 0x00004000
// End address:  0x00007FFF
// Capacity:     4096 x 32-bit words
//
// Read:         Asynchronous
// Writes:       Synchronous, byte-enabled
//
// Program data loaded from dmem.mem
// ============================================================

module dmem (
    input  wire        clk,
    input  wire [31:0] addr,
    input  wire [31:0] write_data,
    input  wire [3:0]  byte_enable,
    output wire [31:0] read_data
);

    (* ram_style = "distributed" *)
    reg [31:0] mem [0:4095];

    // Address relative to 0x00004000
    wire [11:0] word_addr;
    assign word_addr = addr[13:2];

    // Verify complete 16 KB data-memory region
    wire valid_addr;
    assign valid_addr =
        (addr[31:14] == 18'd1);

    // Load initialized data image
    initial begin
        $readmemh("dmem.mem", mem);
    end

    // Asynchronous read of aligned word
    assign read_data = valid_addr
                     ? mem[word_addr]
                     : 32'h00000000;

    // Synchronous writes with independent byte enables
    always @(posedge clk) begin
        if (valid_addr) begin
            if (byte_enable[0])
                mem[word_addr][7:0]
                    <= write_data[7:0];

            if (byte_enable[1])
                mem[word_addr][15:8]
                    <= write_data[15:8];

            if (byte_enable[2])
                mem[word_addr][23:16]
                    <= write_data[23:16];

            if (byte_enable[3])
                mem[word_addr][31:24]
                    <= write_data[31:24];
        end
    end

endmodule