`timescale 1ns/1ps

// D14: Memory-mapped PWM (Case 1 client peripheral).
// reg_addr is the byte offset within the PWM peripheral.
// The system address decoder supplies write_enable.
//
// 0x0 PERIOD  R/W bits 15:0  counter runs 0 .. period-1
// 0x4 DUTY    R/W bits 15:0  output high while count < duty
// 0x8 CTRL    R/W bit 0      enable

module pwm (
    input  wire        clk,
    input  wire        rst,
    input  wire        write_enable,
    input  wire [3:0]  reg_addr,
    input  wire [31:0] write_data,

    output reg  [31:0] read_data,
    output wire        pwm_out,
    output wire        enabled
);

    reg [15:0] period;
    reg [15:0] duty;
    reg        en;
    reg [15:0] count;

    // Register writes
    always @(posedge clk) begin
        if (rst) begin
            period <= 16'd0;
            duty   <= 16'd0;
            en     <= 1'b0;
        end
        else if (write_enable) begin
            case (reg_addr)
                4'h0: period <= write_data[15:0];
                4'h4: duty   <= write_data[15:0];
                4'h8: en     <= write_data[0];
                default: begin
                    // Other offsets change nothing.
                end
            endcase
        end
    end

    // Free-running counter, 0 .. period-1
    always @(posedge clk) begin
        if (rst || !en || period == 16'd0 || count >= period - 16'd1)
            count <= 16'd0;
        else
            count <= count + 16'd1;
    end

    // Reads are combinational
    always @(*) begin
        case (reg_addr)
            4'h0: read_data = {16'h0000, period};
            4'h4: read_data = {16'h0000, duty};
            4'h8: read_data = {31'b0, en};
            default: read_data = 32'h00000000;
        endcase
    end

    assign pwm_out = en && (count < duty);
    assign enabled = en;

endmodule