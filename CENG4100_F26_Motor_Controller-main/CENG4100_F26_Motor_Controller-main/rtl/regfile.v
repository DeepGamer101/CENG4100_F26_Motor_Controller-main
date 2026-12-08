`timescale 1ns/1ps

// D14: Memory-mapped GPIO with polling.
// reg_addr is the byte offset within the GPIO peripheral.
// The system address decoder supplies write_enable.

module gpio (
    input  wire        clk,
    input  wire        rst,
    input  wire        write_enable,
    input  wire [3:0]  reg_addr,
    input  wire [31:0] write_data,
    input  wire [15:0] switches,
    input  wire [4:0]  buttons,

    output reg  [31:0] read_data,
    output reg  [15:0] led_value,
    output reg  [15:0] seg_value
);

    // LED and SEG are writable registers.
    always @(posedge clk) begin
        if (rst) begin
            led_value <= 16'h0000;
            seg_value <= 16'h0000;
        end
        else if (write_enable) begin
            case (reg_addr)
                4'h0: led_value <= write_data[15:0];
                4'hC: seg_value <= write_data[15:0];
                default: begin
                    // Other offsets do not change either register.
                end
            endcase
        end
    end

    // Reads are combinational.
    always @(*) begin
        case (reg_addr)
            4'h0: read_data = {16'h0000, led_value};
            4'h4: read_data = {16'h0000, switches};
            4'h8: read_data = {27'b0, buttons};
            4'hC: read_data = {16'h0000, seg_value};
            default: read_data = 32'h00000000;
        endcase
    end

endmodule