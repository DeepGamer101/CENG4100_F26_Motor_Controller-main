`timescale 1ns/1ps

// RV32I system top level.
// D2/D3/D4: Harvard, LUT RAM, 4 KB IMEM + 16 KB DMEM
// D14: full address decode, polled peripherals, 16-byte UART RX FIFO
// Locked top-level ports are preserved.

module top (
    input  wire        clk,
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnL,
    input  wire        btnR,
    input  wire        btnD,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an,
    input  wire        RsRx,
    output wire        RsTx
);

    // Core clock from clk_gen. Must match CPU_HZ in sw/common/mmio.h.
    // Hardware: 47.62 MHz (MMCM /21). Simulation: clk_gen's model divides the
    // 100 MHz testbench clock by 2 (50 MHz), so the UART uses that there.
`ifdef SYNTHESIS
    localparam integer CLK_HZ = 47619048;
`else
    localparam integer CLK_HZ = 50000000;
`endif

    wire cpu_clk;
    wire clk_locked;

    clk_gen u_clk_gen (
        .clk_in(clk),
        .clk_out(cpu_clk),
        .locked(clk_locked)
    );

    // Reset: btnC, or the clock is not stable yet.
    wire rst;
    assign rst = btnC || !clk_locked;

    // --------------------------------------------------------
    // Core bus
    // --------------------------------------------------------

    wire [31:0] pc;
    wire [31:0] instr;

    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_byte_enable;
    wire        mem_write;
    wire        mem_read;
    wire [31:0] mem_rdata;
    wire        illegal;
    wire        misaligned;
    wire        load_op;
    wire        store_op;
    wire        stall;

    // --------------------------------------------------------
    // D14: full address decode (locked memory map)
    // Only real registers are selected; every other address
    // selects nothing so D9 can flag it as invalid.
    // --------------------------------------------------------

    // 0x0000_4000 - 0x0000_7FFF  data memory
    wire sel_dmem   = (mem_addr[31:14] == 18'h00001);

    // 0x1000_0000 - 0x1000_000C  LED, SW, BTN, SEG
    wire sel_gpio   = (mem_addr[31:4]  == 28'h1000000);

    // 0x1000_1000 - 0x1000_1008  UART_TX, UART_STATUS, UART_RX
    wire sel_uart   = (mem_addr[31:4]  == 28'h1000100) &&
                      (mem_addr[3:2]   != 2'b11);

    // 0x1000_2000 - 0x1000_2004  TIMER_COUNT, TIMER_CTRL
    wire sel_timer  = (mem_addr[31:3]  == 29'h02000400);

    // 0x1000_4000 - 0x1000_4008  PWM_PERIOD, PWM_DUTY, PWM_CTRL
    wire sel_pwm    = (mem_addr[31:4]  == 28'h1000400) &&
                      (mem_addr[3:2]   != 2'b11);

    // 0x1000_F000  TOHOST
    wire sel_tohost = (mem_addr == 32'h1000F000);

    // Unmapped access (D9). Uses the ungated load/store signals so
    // there is no loop through the stall-gated mem_read/mem_write.
    wire mem_access = load_op || store_op;
    wire bad_addr   = mem_access &&
                      !(sel_dmem || sel_gpio || sel_uart ||
                        sel_timer || sel_pwm || sel_tohost);

    // Per-peripheral strobes
    wire gpio_we   = mem_write && sel_gpio  && !rst;
    wire uart_we   = mem_write && sel_uart  && !rst;
    wire uart_re   = mem_read  && sel_uart  && !rst;
    wire timer_we  = mem_write && sel_timer && !rst;
    wire pwm_we    = mem_write && sel_pwm   && !rst;
    wire tohost_we = mem_write && sel_tohost && !rst;

    // --------------------------------------------------------
    // CPU core
    // --------------------------------------------------------

    rv32_core u_core (
        .clk(cpu_clk),
        .rst(rst),
        .pc(pc),
        .instr(instr),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_byte_enable(mem_byte_enable),
        .mem_write(mem_write),
        .mem_read(mem_read),
        .mem_rdata(mem_rdata),
        .illegal(illegal),
        .misaligned(misaligned),
        .load_op(load_op),
        .store_op(store_op),
        .stall(stall)
    );

    // --------------------------------------------------------
    // D8/D9: halt and show
    // Code 1 = illegal / ECALL / EBREAK
    // Code 2 = misaligned load or store
    // Code 3 = load or store to an unmapped address
    // The faulting instruction changes no state; the CPU then
    // stays halted until reset (btnC).
    // --------------------------------------------------------

    wire [3:0] fault_code_now =
        illegal    ? 4'd1 :
        misaligned ? 4'd2 :
        bad_addr   ? 4'd3 :
                     4'd0;

    wire fault_now = !rst && (fault_code_now != 4'd0);

    reg        halted;
    reg [3:0]  fault_code;
    reg [31:0] fault_pc;

    always @(posedge cpu_clk) begin
        if (rst) begin
            halted     <= 1'b0;
            fault_code <= 4'd0;
            fault_pc   <= 32'd0;
        end
        else if (fault_now && !halted) begin
            halted     <= 1'b1;
            fault_code <= fault_code_now;
            fault_pc   <= pc;
`ifndef SYNTHESIS
            $display("\n*** HALT: code=%0d pc=0x%08h instr=0x%08h addr=0x%08h",
                     fault_code_now, pc, instr, mem_addr);
`endif
        end
    end

    assign stall = halted || fault_now;

    // --------------------------------------------------------
    // Instruction memory: 4 KB
    // --------------------------------------------------------

    imem u_imem (
        .addr(pc),
        .instr(instr)
    );

    // --------------------------------------------------------
    // Data memory: 16 KB, byte-enabled (D8)
    // --------------------------------------------------------

    wire [31:0] dmem_rdata;

    dmem u_dmem (
        .clk(cpu_clk),
        .addr(mem_addr),
        .write_data(mem_wdata),
        .byte_enable(sel_dmem ? mem_byte_enable : 4'b0000),
        .read_data(dmem_rdata)
    );

    // --------------------------------------------------------
    // GPIO: LED, SW, BTN, SEG
    // --------------------------------------------------------

    wire [31:0] gpio_rdata;
    wire [15:0] led_value;
    wire [15:0] seg_value;

    gpio u_gpio (
        .clk(cpu_clk),
        .rst(rst),
        .write_enable(gpio_we),
        .reg_addr(mem_addr[3:0]),
        .write_data(mem_wdata),
        .switches(sw),
        .buttons({btnU, btnL, btnR, btnD, btnC}),
        .read_data(gpio_rdata),
        .led_value(led_value),
        .seg_value(seg_value)
    );

    // --------------------------------------------------------
    // UART: 115200 8N1, 16-byte RX FIFO
    // --------------------------------------------------------

    wire [31:0] uart_rdata;
    wire        uart_rx_overflow;

    uart #(
        .CLK_HZ(CLK_HZ),
        .BAUD(115200)
    ) u_uart (
        .clk(cpu_clk),
        .rst(rst),
        .write_enable(uart_we),
        .read_enable(uart_re),
        .reg_addr(mem_addr[3:0]),
        .write_data(mem_wdata),
        .read_data(uart_rdata),
        .rx(RsRx),
        .tx(RsTx),
        .rx_overflow(uart_rx_overflow)
    );

    // --------------------------------------------------------
    // Timer: COUNT (read), CTRL (write 1 to reset)
    // --------------------------------------------------------

    wire [31:0] timer_count;

    timer u_timer (
        .clk(cpu_clk),
        .rst(rst),
        .reset_count(timer_we && (mem_addr[2] == 1'b1) && mem_wdata[0]),
        .count(timer_count)
    );

    // --------------------------------------------------------
    // PWM: PERIOD, DUTY, CTRL (Case 1)
    // --------------------------------------------------------

    wire [31:0] pwm_rdata;
    wire        pwm_out;
    wire        pwm_enabled;

    pwm u_pwm (
        .clk(cpu_clk),
        .rst(rst),
        .write_enable(pwm_we),
        .reg_addr(mem_addr[3:0]),
        .write_data(mem_wdata),
        .read_data(pwm_rdata),
        .pwm_out(pwm_out),
        .enabled(pwm_enabled)
    );

    // --------------------------------------------------------
    // TOHOST test reporting (locked)
    // --------------------------------------------------------

    wire [31:0] tohost_value;
    wire        tohost_done;

    tohost u_tohost (
        .clk(cpu_clk),
        .rst(rst),
        .we(tohost_we),
        .wdata(mem_wdata),
        .value(tohost_value),
        .done(tohost_done)
    );

    // --------------------------------------------------------
    // Load data multiplexer
    // --------------------------------------------------------

    assign mem_rdata =
        sel_dmem  ? dmem_rdata  :
        sel_gpio  ? gpio_rdata  :
        sel_uart  ? uart_rdata  :
        sel_timer ? (mem_addr[2] ? 32'd0 : timer_count) :
        sel_pwm   ? pwm_rdata   :
                    32'd0;

    // --------------------------------------------------------
    // Board outputs
    // --------------------------------------------------------

    // LEDs: LED register, gated by PWM when PWM is enabled.
    // After a riscv-test finishes, show the tohost result instead.
    wire [15:0] led_gpio = pwm_enabled ? (led_value & {16{pwm_out}})
                                       : led_value;

    // Halted: LED[15:12] = fault code, LED[11:0] = faulting PC
    // (IMEM is 4 KB, so 12 bits cover every instruction address).
    assign led = halted      ? {fault_code, fault_pc[11:0]} :
                 tohost_done ? tohost_value[15:0] :
                               led_gpio;

    // Seven-segment display: the SEG register (four hex digits).
    // Halted: shows E00c, where c is the fault code (D9 halt and show).
    wire [15:0] display_value = halted ? {4'hE, 8'h00, fault_code}
                                       : seg_value;

    sevenseg u_sevenseg (
        .clk(cpu_clk),
        .rst(rst),
        .value(display_value),
        .seg(seg),
        .dp(dp),
        .an(an)
    );

endmodule