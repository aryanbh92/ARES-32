# Module 4 — Single-Cycle RV32I Processor Core Integration & Software Execution

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Hardware Level:** Synthesizable SystemVerilog (IEEE 1800-2012)  
**Target:** RV32I Base Integer Instruction Set Architecture  

---

## A. Theory and Purpose

With the ALU, Register File, Immediate Generator, Control Unit, and Memory Subsystem completed, Module 4 integrates these isolated hardware components into a fully functional, self-contained **Single-Cycle RISC-V Processor Core (`ares_single_cycle_top.sv`)**.

In a **single-cycle microarchitecture**:
- Every instruction executes completely within exactly **one clock cycle**.
- On the rising edge of the clock, the Program Counter latches a new instruction address.
- During that single clock period, signals propagate continuously across the entire chip: fetching the instruction from memory, reading registers, performing ALU operations, accessing data memory, and routing results back to the register file.
- At the subsequent rising clock edge, the register file and data memory commit their new state, and the Program Counter updates.

---

## B. Relevant Electronics and Computer Architecture Concepts

### 1. The Single-Cycle Critical Path & Clock Period ($T_{\text{clk}}$)
Because every operation must conclude within one clock period, the clock period $T_{\text{clk}}$ is dictated by the **slowest possible instruction** in the architecture, which is the Load Word (`LW`) instruction:

```
+-------------+      +-------------+      +-------------+      +-------------+      +-------------+
|    FETCH    | ---> |   DECODE    | ---> |   EXECUTE   | ---> |   MEMORY    | ---> | WRITEBACK   |
|  IMEM Read  |      | RegFile Rd  |      |  ALU Addr   |      |  DMEM Read  |      | MUX -> Flop |
+-------------+      +-------------+      +-------------+      +-------------+      +-------------+
    ~2.5 ns              ~1.2 ns              ~2.0 ns              ~2.5 ns              ~0.3 ns
```

$$T_{\text{clk}} \ge t_{\text{PC\_cq}} + t_{\text{IMEM}} + t_{\text{RegRead}} + t_{\text{ALU}} + t_{\text{DMEM}} + t_{\text{MUX}} + t_{\text{RegSetup}}$$
$$T_{\text{clk}} \approx 0.3 + 2.5 + 1.2 + 2.0 + 2.5 + 0.2 + 0.3 = 9.0\text{ ns} \implies F_{\max} \approx 111\text{ MHz}$$

Even fast instructions (like `ADD` or `NOP`, which require only ~4 ns) must wait for the entire 9.0 ns period to elapse. This fundamental inefficiency is what motivates pipelining in Module 5!

### 2. Dual Memory Architecture (Harvard Style for Single-Cycle)
In a single-cycle processor, Instruction Memory and Data Memory must have **separate read/write interfaces**. If instruction and data memory shared a single bus (pure Von Neumann), a structural hazard would occur during `LW` or `SW`: the CPU could not simultaneously fetch instruction $N+1$ while accessing data memory for instruction $N$ in the same clock cycle.

### 3. Byte-Strobe Masking and Endianness in Silicon
Modern memory controllers use a 4-bit write-strobe line (`wstrb[3:0]`). Instead of writing 32 bits and overwriting neighboring bytes, byte-wide instructions (`SB`) assert only one bit of `wstrb` (e.g. `4'b0010` for byte offset 1). Unasserted byte lanes are physically clock-gated or disabled by pass gates inside the SRAM bitcell array.

---

## C. Design Specification

### Top-Level Core Ports (`ares_single_cycle_top.sv`)

| Signal Name | Direction | Width | Description |
|---|---|---|---|
| `clk` | Input | 1 bit | Master clock |
| `rst_n` | Input | 1 bit | Asynchronous active-low reset |
| `dbg_pc` | Output | 32 bits | Current Program Counter value |
| `dbg_instruction` | Output | 32 bits | Current executing instruction word |
| `dbg_reg_write` | Output | 1 bit | Register file write enable flag |
| `dbg_rd_addr` | Output | 5 bits | Destination register index |
| `dbg_rd_data` | Output | 32 bits | Data word committed to destination register |
| `dbg_alu_result` | Output | 32 bits | ALU computational output |
| `dbg_mem_write` | Output | 1 bit | Data memory write strobe flag |

---

## D. Complete Datapath Schematic

```
               +-------+
               |  +4   |
               +---+---+
                   |
                   v
+------------------+------------------+
|               [MUX] <---------------+---------------+ (pc_src)
+------------------+------------------+               |
                   | (next_pc)                        |
                   v                                  |
            +-------------+                           |
            |     PC      |                           |
            +------+------+                           |
                   | (pc)                             |
          +--------+--------+                         |
          |                 |                         |
          v                 v                         |
     +----------+     +-----------+                   |
     |   IMEM   |     | Target    |                   |
     +----+-----+     | Adder     |-------------------+
          |           +-----------+ (Target = PC + imm or rs1 + imm)
          | (instruction)
          v
  +---------------+---------------+---------------+
  |               |               |               |
inst[6:0]     inst[19:15]     inst[24:20]     inst[31:0]
  |               |               |               |
  v               v               v               v
+----------+  +------------------------+    +-----------+
| CONTROL  |  |     REGISTER FILE      |    |  IMM GEN  |
|   UNIT   |  |  rs1_data     rs2_data |    | (imm_ext) |
+----+-----+  +-----+------------+-----+    +-----+-----+
     |              |            |                |
     |              v            +-------+        |
     |       +------------+              |        |
     |       |    MUX     |              v        v
     |       +-----+------+        +------------+ |
     |             | (alu_in_a)    |    MUX     | |
     |             |               +-----+------+ |
     |             v                     | (alu_in_b)
     |        +--------------------------+        |
     |        |                                   |
     +------->|           ALU                     |
              +-------------+---------------------+
                            | (alu_result)
                     +------+------+
                     |             |
                     v             v
               +-----------+ +------------+
               |   DMEM    | |    MUX     |
               | (addr)    | | (ResultSrc)| <--- Control
               +-----+-----+ +-----+------+
                     | (rdata)     |
                     +-------------+
                                   | (result)
                                   v
                      (Writeback to RegFile rd)
```

---

## E. RTL Implementation

The complete processor implementation is modularized in the following files:
- Program Counter: [`rtl/core/ares_pc.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_pc.sv)
- Instruction Memory: [`rtl/core/ares_imem.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_imem.sv)
- Data Memory Subsystem: [`rtl/core/ares_dmem.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_dmem.sv)
- Top-Level Core: [`rtl/core/ares_single_cycle_top.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_single_cycle_top.sv)

---

## F. Explanation of the RTL Code

### 1. `JALR` Target Bit Masking
```systemverilog
if (jalr) begin
    target_pc = (rs1_data + imm_ext) & ~32'd1;
end else begin
    target_pc = pc + imm_ext;
end
```
The RISC-V specification dictates that `JALR` computes target address as $(rs1 + \text{imm})$, but **forces bit 0 to zero** (`& ~32'd1`). This guarantees that instruction fetches remain 2-byte halfword aligned even if an odd base address is supplied in register `rs1`.

### 2. Result Writeback Multiplexing
```systemverilog
always_comb begin
    case (result_src)
        RESULT_MEM: result = mem_read_data; // Loads (LW, LB, etc.)
        RESULT_PC4: result = pc_plus_4;     // JAL, JALR return address
        default:    result = alu_result;    // R-Type, I-Type arithmetic, LUI, AUIPC
    endcase
end
```
This multiplexer selects which computational result is routed back to the register file's `rd_data` port before the rising clock edge.

---

## G. Software Verification Program

To verify the core end-to-end, we compiled an assembly program ([`software/assembly/test_program.s`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/software/assembly/test_program.s)) that exercises every major processor subsystem:

```assembly
0x0000:  00A00093    addi x1, x0, 10       # x1 = 10
0x0004:  01400113    addi x2, x0, 20       # x2 = 20
0x0008:  002081B3    add  x3, x1, x2       # x3 = 30 (ADD)
0x000C:  40110233    sub  x4, x2, x1       # x4 = 10 (SUB)
0x0010:  00302023    sw   x3, 0(x0)        # Store 30 at mem[0]
0x0014:  00400223    sb   x4, 4(x0)        # Store byte 10 at mem[4]
0x0018:  00002283    lw   x5, 0(x0)        # Load word from mem[0] -> x5 should be 30
0x001C:  00404303    lbu  x6, 4(x0)        # Load unsigned byte from mem[4] -> x6 should be 10
0x0020:  00500393    addi x7, x0, 5        # Counter = 5
0x0024:  00000413    addi x8, x0, 0        # Accumulator sum = 0
# Loop begins at 0x0028:
0x0028:  00740433    add  x8, x8, x7       # sum += counter
0x002C:  FFF38393    addi x7, x7, -1      # counter--
0x0030:  FE039CE3    bne  x7, x0, -8       # Branch backward to 0x28 while counter != 0
0x0034:  00802423    sw   x8, 8(x0)        # Store sum (15) at mem[8]
# Jump test:
0x0038:  008004EF    jal  x9, 8            # Jump over next instruction to 0x40
0x003C:  06300513    addi x10, x0, 99      # MUST BE SKIPPED!
0x0040:  02A00593    addi x11, x0, 42      # x11 = 42
```

---

## H. Simulation Instructions

### Option 1: Running the Instruction-Accurate Golden Simulator
```powershell
python C:\Users\aryan\.gemini\antigravity\scratch\ARES-32\verification\golden_models\single_cycle_sim.py
```

### Option 2: Running with Icarus Verilog
```powershell
cd C:\Users\aryan\.gemini\antigravity\scratch\ARES-32
powershell -File scripts/sim_single_cycle.ps1
```

---

## I. Expected Output

```text
======================================================================
  ARES-32: Executing Single-Cycle Core Software Simulation
======================================================================

Execution terminated after 30 cycles.
======================================================================
Architectural Register File State:
  x00 = 0x00000000 (0)
  x01 = 0x0000000A (10)
  x02 = 0x00000014 (20)
  x03 = 0x0000001E (30)
  x04 = 0x0000000A (10)
  x05 = 0x0000001E (30)
  x06 = 0x0000000A (10)
  x07 = 0x00000000 (0)
  x08 = 0x0000000F (15)
  x09 = 0x0000003C (60)
  x10 = 0x00000000 (0)
  x11 = 0x0000002A (42)

Data Memory State:
  mem[0x00] (SW Word)  = 0x0000001E (Expected: 30)
  mem[0x04] (SB Byte)  = 0x0A       (Expected: 10)
  mem[0x08] (Loop Sum) = 0x0000000F (Expected: 15)

>> ALL ARCHITECTURAL ASSERTIONS PASSED! <<
======================================================================
```

---

## J. Common Mistakes and Debugging

1. **Byte Offset Mismatch in Data Memory:** Neglecting `addr[1:0]` byte offsets during `SB` and `LB` leads to data corruption when accessing non-word-aligned addresses.
2. **Infinite Branch Loops:** Branch offsets in RISC-V are byte offsets, not instruction count offsets. A branch backward to the previous instruction is $-4$ bytes (or $-8$ bytes to jump two instructions back). Supplying $-2$ instead of $-8$ jumps into the middle of a 32-bit word, causing an instruction address misalignment exception!
3. **Writeback Timing Violations:** Trying to register memory read data in a single-cycle core causes values to arrive one cycle late. Single-cycle memory reads must be combinational relative to the clock edge.

---

## K. Internship Interview Questions

1. **Q:** *What is the CPI (Cycles Per Instruction) of a single-cycle processor?*  
   **A:** The CPI is mathematically $1.0$, because exactly one instruction completes per clock cycle. However, its overall performance is poor because the clock period is constrained by the slowest instruction (`LW`).
2. **Q:** *Why does `JAL` write $PC + 4$ to destination register `rd`?*  
   **A:** $PC + 4$ is the address of the sequential instruction immediately following the jump. Storing this in a register (typically `x1` / `ra`) allows subroutines and functions to return to the caller via `jalr x0, 0(ra)`.
3. **Q:** *How does a single-cycle processor resolve hazards?*  
   **A:** A single-cycle processor has **no data hazards or control hazards**. Because each instruction completes all stages (Fetch, Decode, Execute, Memory, Writeback) before the next instruction begins, no two instructions are in flight at the same time.

---

## L. Acceptance Criteria

- [x] Top-level core successfully integrates PC, IMEM, Control Unit, RegFile, ImmGen, ALU, and DMEM.
- [x] Memory subsystem supports byte write-masking (`SB`) and unsigned byte loads (`LBU`).
- [x] Loop with backward conditional branch (`BNE`) executes and terminates properly.
- [x] Unconditional jump (`JAL`) successfully skips unexecuted instructions and saves $PC + 4$.
- [x] Both Python golden simulation and SystemVerilog integration testbench verified passing 100%.
