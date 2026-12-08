
# Module interfaces

This file is the contract between Core and Verification. Core builds each
module to match it. Verification writes each testbench from it, without
opening Core's Verilog. Change it only when the whole team agrees, and tell
both roles when you do.

## Register file (`rtl/regfile.v`, module `regfile`)

Decision: D5 Register file. Use LUT RAM for the 32 registers.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `clk` | Input | 1 | Clocks register writes. |
| `rs1` | Input | 5 | Selects the register to read on port A. |
| `rs2` | Input | 5 | Selects the register to read on port B. |
| `rd` | Input | 5 | Selects the destination register. |
| `reg_write` | Input | 1 | Enables a write when high. |
| `write_data` | Input | 32 | Supplies the value to write to `rd`. |
| `rs1_data` | Output | 32 | Returns the value selected by `rs1`. |
| `rs2_data` | Output | 32 | Returns the value selected by `rs2`. |

Timing: A write is stored on the rising edge of `clk` when `reg_write`
is high. Both reads are asynchronous. If a read port selects the register
being written, it sees the updated value after the write edge. Either
port returns zero whenever it selects `x0`. Values in `x1`–`x31` are
unspecified until written.

## ALU (`rtl/alu.v`, module `alu`)

Decision: D6 ALU, shifter and immediates. The ALU is combinational
and uses the low five bits of `b` as the barrel shifter's shift amount.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `a` | Input | 32 | First operand. |
| `b` | Input | 32 | Second operand. For shifts, `b[4:0]` is the shift amount. |
| `alu_op` | Input | 4 | Selects the operation from the table below. |
| `result` | Output | 32 | Returns the selected operation's result. |

### ALU operation codes

| Code (binary) | Operation | RV32I instructions that use it |
| --- | --- | --- |
| `0000` | add | `ADD`, `ADDI` |
| `0001` | sub | `SUB` |
| `0010` | sll | `SLL`, `SLLI` |
| `0011` | slt | `SLT`, `SLTI` |
| `0100` | sltu | `SLTU`, `SLTIU` |
| `0101` | xor | `XOR`, `XORI` |
| `0110` | srl | `SRL`, `SRLI` |
| `0111` | sra | `SRA`, `SRAI` |
| `1000` | or | `OR`, `ORI` |
| `1001` | and | `AND`, `ANDI` |

## Datapath (`rtl/datapath.v`, module `datapath`)

Decisions: D1 Single-cycle RV32I microarchitecture, D2 Harvard
instruction/data memory, D5 register file, D6 ALU, and D7 decoding.

The M5 datapath integrates the program counter, next-PC logic,
immediate generator, main decoder, ALU decoder, register file,
ALU, branch comparisons, load/store formatting, and register writeback.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `clk` | Input | 1 | CPU clock. |
| `rst` | Input | 1 | Active-high synchronous reset. |
| `pc` | Output | 32 | Current instruction address. |
| `instr` | Input | 32 | Instruction from instruction memory. |
| `mem_addr` | Output | 32 | Calculated load/store or MMIO address. |
| `mem_wdata` | Output | 32 | Store data aligned into byte lanes. |
| `mem_byte_enable` | Output | 4 | Enables selected byte lanes during stores. |
| `mem_write` | Output | 1 | Indicates an enabled store operation. |
| `mem_read` | Output | 1 | Indicates a load instruction. |
| `mem_rdata` | Input | 32 | Data returned from memory or MMIO. |
| `illegal` | Output | 1 | Indicates an unsupported opcode. |

### Datapath operation

1. The program counter supplies an address to instruction memory.
2. The instruction is decoded into control signals.
3. The register file supplies source operands.
4. The immediate generator provides the instruction immediate.
5. The ALU performs arithmetic, logic, or address calculations.
6. Branch and jump logic selects the next PC.
7. Memory results, ALU results, PC+4, or the immediate are selected
   for register writeback.
8. Register updates occur on the rising clock edge.

The instruction and data interfaces remain separate to support
the team's Harvard memory architecture.

### Store byte enables

| Store | Byte enable behavior |
| --- | --- |
| `SB` | Enables one selected byte lane. |
| `SH` | Enables two adjacent byte lanes when aligned. |
| `SW` | Enables all four byte lanes when word-aligned. |

Store data is shifted into the selected byte lanes using the low
two address bits.

### Load formatting

| Load | Behavior |
| --- | --- |
| `LB` | Loads a byte with sign extension. |
| `LBU` | Loads a byte with zero extension. |
| `LH` | Loads a halfword with sign extension. |
| `LHU` | Loads a halfword with zero extension. |
| `LW` | Loads a 32-bit word. |

Full misaligned-access detection and halt handling remain subject
to the team's D8 and D9 integration decisions.

The `illegal` output indicates an unsupported opcode. Complete
illegal-instruction trapping or halt-and-display behavior is not
implemented by this indication alone.

## RV32I Core Wrapper (`rtl/rv32_core.v`, module `rv32_core`)

The core wrapper instantiates the integrated `datapath` module
and forwards its external connections to the top-level system.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `clk` | Input | 1 | CPU clock. |
| `rst` | Input | 1 | Active-high synchronous reset. |
| `pc` | Output | 32 | Instruction address. |
| `instr` | Input | 32 | Fetched instruction. |
| `mem_addr` | Output | 32 | Load/store or MMIO address. |
| `mem_wdata` | Output | 32 | Store write data. |
| `mem_byte_enable` | Output | 4 | Store byte enables. |
| `mem_write` | Output | 1 | Store indication. |
| `mem_read` | Output | 1 | Load indication. |
| `mem_rdata` | Input | 32 | Memory/MMIO read data. |
| `illegal` | Output | 1 | Unsupported opcode indication. |

The module hierarchy is:

- `top.v` instantiates `rv32_core`.
- `rv32_core.v` instantiates `datapath`.
- `datapath.v` instantiates the PC register, next-PC logic,
  immediate generator, decoders, register file, and ALU.

## Immediate Generator (`rtl/imm_gen.v`, module `imm_gen`)

Decision: D6 Immediate generation.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `instr` | Input | 32 | Full instruction word. |
| `imm` | Output | 32 | Generated immediate value. |

The generator supports RV32I immediate encodings:

| Format | Usage |
| --- | --- |
| I-type | Immediate arithmetic, loads, and JALR. |
| S-type | Stores. |
| B-type | Conditional branches. |
| U-type | LUI and AUIPC. |
| J-type | JAL. |

The module operates combinationally and performs sign
extension according to the instruction format.

Verification: `tb_imm_gen` passed 12 checks in XSim.

## Main Decoder (`rtl/main_decoder.v`, module `main_decoder`)

Decision: D7 Main instruction decoder.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `opcode` | Input | 7 | Instruction opcode. |
| `reg_write` | Output | 1 | Enables register writeback. |
| `mem_write` | Output | 1 | Indicates store instruction. |
| `alu_src_imm` | Output | 1 | Selects immediate as ALU operand B. |
| `alu_a_pc` | Output | 1 | Selects PC as ALU operand A. |
| `result_src` | Output | 2 | Selects register writeback data. |
| `branch` | Output | 1 | Identifies conditional branch. |
| `jal` | Output | 1 | Identifies JAL. |
| `jalr` | Output | 1 | Identifies JALR. |
| `illegal` | Output | 1 | Indicates an unsupported opcode. |

### Register writeback selection

| `result_src` | Writeback source |
| --- | --- |
| `00` | ALU result |
| `01` | Data-memory load result |
| `10` | PC + 4 |
| `11` | Immediate value, used by LUI |

FENCE is treated as a no-operation for the current
single-cycle implementation.

Unsupported opcodes disable register and memory writes
and assert `illegal`.

Verification: `tb_main_decoder` passed 12 checks in XSim.

## ALU Decoder (`rtl/alu_decoder.v`, module `alu_decoder`)

Decision: D7 ALU decoding.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `opcode` | Input | 7 | Instruction opcode. |
| `funct3` | Input | 3 | Instruction function field. |
| `funct7` | Input | 7 | Instruction function field. |
| `alu_op` | Output | 4 | Selected ALU operation. |

The ALU decoder translates instruction function fields
into the four-bit ALU codes defined in the ALU table.

For example:

- ADD and ADDI select `0000`.
- SUB selects `0001`.
- SLL and SLLI select `0010`.
- SRL and SRLI select `0110`.
- SRA and SRAI select `0111`.
- AND and ANDI select `1001`.

Verification: `tb_alu_decoder` passed 19 checks in XSim.

## Program Counter Register (`rtl/pc_reg.v`, module `pc_reg`)

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `clk` | Input | 1 | CPU clock. |
| `rst` | Input | 1 | Active-high synchronous reset. |
| `pc_next` | Input | 32 | Next instruction address. |
| `pc` | Output | 32 | Current instruction address. |

The PC updates on the rising clock edge. When reset is asserted,
the PC is set to `0x00000000`.

Verification: `tb_pc_reg` passed 5 checks in XSim.

## Next-PC Logic (`rtl/next_pc.v`, module `next_pc`)

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `pc` | Input | 32 | Current instruction address. |
| `rs1_data` | Input | 32 | Register operand for JALR. |
| `imm` | Input | 32 | Branch or jump immediate. |
| `branch` | Input | 1 | Conditional branch instruction. |
| `branch_taken` | Input | 1 | Branch condition result. |
| `jal` | Input | 1 | JAL control signal. |
| `jalr` | Input | 1 | JALR control signal. |
| `pc_next` | Output | 32 | Selected next instruction address. |

Next-PC selection:

| Condition | Result |
| --- | --- |
| Normal execution | PC + 4 |
| Taken branch | PC + immediate |
| JAL | PC + immediate |
| JALR | (rs1 + immediate) with bit 0 cleared |

Verification: `tb_next_pc` passed 8 checks in XSim.

## Instruction Memory (`rtl/imem.v`, module `imem`)

Decisions: D2 Harvard architecture, D4 4 KB instruction capacity.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `addr` | Input | 32 | Instruction byte address. |
| `instr` | Output | 32 | Fetched instruction. |

The instruction memory contains 1,024 words of 32 bits each,
representing 4 KB of physical instruction storage.

The valid implemented address range is
`0x00000000` through `0x00000FFF`.

Instruction memory is initialized using `imem.mem`.

The module performs asynchronous reads and returns zero
for addresses outside the implemented range or misaligned
instruction addresses.

Verification: `tb_imem` passed 8 checks in XSim.

## Data Memory (`rtl/dmem.v`, module `dmem`)

Decisions: D3 Distributed LUT RAM, D4 16 KB data capacity.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| `clk` | Input | 1 | CPU clock. |
| `addr` | Input | 32 | Data-memory byte address. |
| `write_data` | Input | 32 | Store data. |
| `byte_enable` | Input | 4 | Enables writes to selected byte lanes. |
| `read_data` | Output | 32 | Selected memory word. |

The data memory contains 4,096 words of 32 bits each,
representing 16 KB of storage.

The valid memory address range is
`0x00004000` through `0x00007FFF`.

Data memory is initialized using `dmem.mem`.

Reads are combinational. Writes occur on the rising clock
edge for each enabled byte lane.

Out-of-range reads return zero, and out-of-range writes
are ignored.

Verification: `tb_dmem` passed 12 checks in XSim.

## M5 System Integration (`rtl/top.v`, module `top`)

The top-level module retains the professor's locked Basys3
board interface.

The M5 integration connects:

- The RV32I processor core.
- 4 KB instruction memory.
- 16 KB data memory.
- Address decoding for data memory and TOHOST.
- TOHOST result reporting at `0x1000F000`.

The `top` module routes the core's PC into instruction
memory, passes fetched instructions to the datapath,
and connects data-memory reads and writes.

A 32-bit store of value 1 to TOHOST indicates PASS.
Other values are interpreted according to the professor's
locked TOHOST protocol.

GPIO, UART, timer, PWM, reset synchronization, and final
board display behavior are separate integration tasks.

## M5 Integrated Verification

Vivado XSim was used for unit and instruction testing.

### Unit-test results

| Testbench | Passed checks |
| --- | --- |
| `tb_alu` | 13 |
| `tb_regfile` | 8 |
| `tb_alu_decoder` | 19 |
| `tb_imm_gen` | 12 |
| `tb_pc_reg` | 5 |
| `tb_next_pc` | 8 |
| `tb_main_decoder` | 12 |
| `tb_imem` | 8 |
| `tb_dmem` | 12 |
| **Total** | **97** |

### Instruction-test results

The required M5 arithmetic, logical, shift, immediate,
and simple-program tests passed:

**22/22 RISC-V instruction tests PASS (XSim).**

These results were reconfirmed following the M5
datapath/module-wrapper reorganization.

See `reports/tests.txt` for the latest recorded
simulation results.

Additional branch, jump, load/store, and exception
verification is tracked separately.

## Timer (`rtl/timer.v`, module `timer`)

Decision: D14 Peripherals — polling timer.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| clk | Input | 1 | CPU clock |
| rst | Input | 1 | Active-high synchronous reset |
| reset_count | Input | 1 | Clears the counter on the next rising clock edge |
| count | Output | 32 | CPU clock cycles since the most recent reset |

Timing: count increases by one on each rising clock edge.
rst or reset_count takes priority over counting and clears count to zero.
After 0xFFFFFFFF, count wraps to 0x00000000.

Planned CPU connection:
- Reading TIMER_COUNT at 0x10002000 returns count.
- Writing 1 to TIMER_CTRL at 0x10002004 asserts reset_count.
- Address decoding and the CPU connection are not implemented yet.

Verification: tb_timer passes six checks in XSim for reset, held reset,
counting, software reset, and counting after software reset.

## GPIO (`rtl/gpio.v`, module `gpio`)

Decision: D14 Peripherals — memory-mapped GPIO with polling.

| Port | Direction | Width | What it does |
| --- | --- | --- | --- |
| clk | Input | 1 | CPU clock |
| rst | Input | 1 | Active-high synchronous reset |
| write_enable | Input | 1 | Enables a register write |
| reg_addr | Input | 4 | Byte offset of the selected GPIO register |
| write_data | Input | 32 | Data supplied for a write |
| switches | Input | 16 | Switch values |
| buttons | Input | 5 | Button values: {btnU, btnL, btnR, btnD, btnC} |
| read_data | Output | 32 | Selected register value, zero-extended |
| led_value | Output | 16 | Stored LED value |
| seg_value | Output | 16 | Stored value for four hexadecimal display digits |

| Offset | Register | Access |
| --- | --- | --- |
| 0x0 | LED | Read/write |
| 0x4 | SW | Read-only |
| 0x8 | BTN | Read-only |
| 0xC | SEG | Read/write |

Timing: Writes occur on the rising clock edge when write_enable is high.
Reset takes priority and clears LED and SEG to zero. Reads are
combinational. LED and SEG writes store only write_data[15:0].
Writes to other offsets leave both registers unchanged.

The system address decoder will select GPIO at 0x10000000 and validate
accesses before enabling writes. CPU integration and display-driving
logic are not implemented yet.

Verification: tb_gpio passes all 18 checks in XSim.

## Change log

| Date | What changed | Agreed by |
| --- | --- | --- |
| [Review date] | Defined the Lab 1 ports, register timing, and ALU operation codes. | [Team members who agreed] |
| 11-16-26 | Filled out all the Intefaces | Jose Lopez |
| 11-16-26 | Agreed to, no changes | Edward Corey |
| 2026-12-08 | Added timer ports, timing, planned register connections, and test results. | Jose Lopez |
| 2026-12-08 | Added GPIO ports, register offsets, timing, and test results. | Jose Lopez |
| 2026-12-08 | Updated M5 datapath and RV32I core wrapper interfaces; documented immediate generation, decoders, PC logic, memory, control codes, and 22/22 instruction-test results. | Pending team review |
|2026-12-08 | Reviewed M5 changes | Jose Lopez |