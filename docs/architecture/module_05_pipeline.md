# Module 5 — Five-Stage Pipelined RV32I Processor & Hazard Management

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Hardware Level:** Synthesizable SystemVerilog (IEEE 1800-2012)  
**Target:** RV32I Base Integer Instruction Set Architecture  

---

## A. Theory and Purpose

While the single-cycle processor completed in Module 4 is functional, its operating frequency is fundamentally crippled ($F_{\max} \approx 111\text{ MHz}$) because every instruction must traverse the entire datapath (Fetch, Decode, Execute, Memory, and Writeback) within a single clock period.

**Pipelining** divides the monolithic datapath into five discrete, balanced stages separated by **Pipeline Registers**:
1. **IF (Instruction Fetch):** Fetch instruction from IMEM, increment PC.
2. **ID (Instruction Decode):** Decode opcode, read register file, generate immediate.
3. **EX (Execute):** ALU computation, resolve branch condition, calculate target address.
4. **MEM (Memory Access):** Read or write data memory with byte-strobe masking.
5. **WB (Writeback):** Commit computational or loaded results back to the register file.

By executing five instructions simultaneously—each in a different stage of completion—pipelining reduces the clock period $T_{\text{clk}}$ from the sum of all stages down to the delay of the single longest stage:
$$T_{\text{clk(pipelined)}} \approx \max(t_{\text{IF}}, t_{\text{ID}}, t_{\text{EX}}, t_{\text{MEM}}, t_{\text{WB}}) + t_{\text{reg\_cq}} + t_{\text{reg\_setup}} \approx 2.8\text{ ns}$$
$$F_{\max} \approx \frac{1}{2.8\text{ ns}} \approx 357\text{ MHz} \quad (\mathbf{3.2\times\text{ speedup over single-cycle!}})$$

---

## B. Relevant Electronics and Computer Architecture Concepts

### 1. Structural Hazards
A structural hazard occurs when two instructions attempt to access the same hardware resource simultaneously. In ARES-32:
- Instruction Memory (accessed in IF) and Data Memory (accessed in MEM) have separate, dedicated buses (Harvard interface), eliminating memory structural hazards.
- The Register File is read in ID (asynchronously) and written in WB (synchronously on clock edges). To prevent race conditions when reading and writing the same register in the same cycle, the register file incorporates **Internal Forwarding (Write-Through Bypassing)**.

### 2. Data Hazards & Data Forwarding (Bypassing)
A Read-After-Write (RAW) data hazard occurs when an instruction in Decode or Execute depends on the result of an instruction currently in Execute, Memory, or Writeback:
```assembly
add x1, x2, x3   # Produces x1 (available at end of EX)
sub x4, x1, x5   # Needs x1 immediately in EX!
```
Without forwarding, the second instruction would have to stall for 2 full clock cycles until `add` writes `x1` back in the WB stage.
- **The Forwarding Solution:** The result of the `add` instruction is already physically present at the output of the ALU in the EX/MEM stage register.
- The **Forwarding Unit (`ares_forwarding_unit.sv`)** detects this address match (`ex_mem_rd == id_ex_rs1`) and combinationally routes the ALU result directly to the ALU operand multiplexer, **eliminating data stalls completely**!

### 3. The Load-Use Hazard & Stall Bubbles
What happens if the producing instruction is a `LOAD` (`LW`)?
```assembly
lw  x1, 0(x2)    # Data is NOT available until end of MEM stage!
add x3, x1, x4    # Needs x1 in EX stage
```
Because memory data is not physically retrieved until the end of the MEM stage, **it cannot be forwarded backward in time to EX**. 
Hardware **must stall the pipeline for 1 clock cycle**:
- **Freeze PC:** Hold current PC so the next instruction is not fetched.
- **Freeze IF/ID:** Hold the dependent instruction in the Decode stage.
- **Inject Bubble into ID/EX:** Clear the control signals in ID/EX to a `NOP` (de-asserting `reg_write` and `mem_write`).

### 4. Control Hazards & Pipeline Flushing
When a conditional branch (`BEQ`) or unconditional jump (`JAL`) is taken in the EX stage, the instructions that were sequentially fetched behind it into `IF/ID` and `ID/EX` are speculative and invalid.
- The **Hazard Detection Unit (`ares_hazard_unit.sv`)** asserts `flush_if_id = 1` and `flush_id_ex = 1`, turning both pipeline registers into harmless `NOP` bubbles (cancelling 2 invalid instructions).
- The Program Counter is simultaneously redirected to the computed branch target address.

---

## C. Design Specification

### Pipeline Registers

| Register Module | Input Stage | Output Stage | Staged Data & Control Signals |
|---|---|---|---|
| `ares_pipe_if_id` | IF | ID | `pc`, `instruction`, supports `stall` and `flush` |
| `ares_pipe_id_ex` | ID | EX | `pc`, `rs1_data`, `rs2_data`, `imm_ext`, `rs1_addr`, `rs2_addr`, `rd_addr`, `funct3`, all control signals |
| `ares_pipe_ex_mem`| EX | MEM | `alu_result`, `write_data` (forwarded `rs2`), `rd_addr`, `pc_plus_4`, `funct3`, `reg_write`, `mem_write`, `mem_read`, `result_src` |
| `ares_pipe_mem_wb`| MEM | WB | `alu_result`, `mem_read_data`, `rd_addr`, `pc_plus_4`, `reg_write`, `result_src` |

### Forwarding Control Truth Table (`ares_forwarding_unit`)

| Condition | Forward Select (`forward_a` / `forward_b`) | Forwarded Data Source |
|---|---|---|
| `ex_mem_reg_write && (ex_mem_rd != 0) && (ex_mem_rd == id_ex_rs)` | `2'b10` | `ex_mem_alu_result` (EX-to-EX) |
| `mem_wb_reg_write && (mem_wb_rd != 0) && (mem_wb_rd == id_ex_rs)` | `2'b01` | `result_wb` (MEM-to-EX) |
| No Hazard Detected | `2'b00` | `id_ex_rs_data` (From RegFile) |

---

## D. Block Diagram

```
[IF STAGE]           [ID STAGE]             [EX STAGE]             [MEM STAGE]          [WB STAGE]

  +-------+            +-------+              +-------+              +-------+
  | IF/ID |            | ID/EX |              |EX/MEM |              |MEM/WB |
  | Reg   |            | Reg   |              | Reg   |              | Reg   |
  +---+---+            +---+---+              +---+---+              +---+---+
      |                    |                      |                      |
      |                    |   +--------------+   |                      |
      |                    +-->| Forwarding   |<--+                      |
      |                        | Unit         |<-------------------------+
      |                        +------+-------+
      |                               | (forward_a, forward_b)
      |                               v
      |                        +--------------+       +--------------+
      |                        |   ALU MUX    |       |  Data Memory |
      |                        |  & ALU Core  |------>|  (DMEM)      |----+----> Result
      |                        +--------------+       +--------------+     |   Writeback
      |                               |                                    |   to RegFile
      v                               v                                    |
+-------------+               +---------------+                            |
| Hazard Unit |-------------->| Branch Target |                            |
| (Stall/Flush|<-- pc_src_ex -| Resolution    |                            |
+-------------+               +---------------+                            |
      |                                                                    |
      +====================================================================+
```

---

## E. RTL Implementation

The 5-stage pipelined architecture is modularized in the repository:
- Pipeline Register IF/ID: [`rtl/pipeline/ares_pipe_if_id.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/pipeline/ares_pipe_if_id.sv)
- Pipeline Register ID/EX: [`rtl/pipeline/ares_pipe_id_ex.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/pipeline/ares_pipe_id_ex.sv)
- Pipeline Register EX/MEM: [`rtl/pipeline/ares_pipe_ex_mem.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/pipeline/ares_pipe_ex_mem.sv)
- Pipeline Register MEM/WB: [`rtl/pipeline/ares_pipe_mem_wb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/pipeline/ares_pipe_mem_wb.sv)
- Data Forwarding Unit: [`rtl/hazards/ares_forwarding_unit.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/hazards/ares_forwarding_unit.sv)
- Hazard Detection Unit: [`rtl/hazards/ares_hazard_unit.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/hazards/ares_hazard_unit.sv)
- Top-Level Pipelined Core: [`rtl/core/ares_pipeline_top.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_pipeline_top.sv)

---

## F. Explanation of the RTL Code

### 1. EX Hazard Priority over MEM Hazard
```systemverilog
if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1)) begin
    forward_a = 2'b10; // EX-to-EX has highest priority!
end else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1)) begin
    forward_a = 2'b01; // MEM-to-EX
end
```
Consider code like:
```assembly
add x1, x2, x3   # Instruction 1 (writes x1)
add x1, x1, x4   # Instruction 2 (also writes x1!)
add x5, x1, x6   # Instruction 3 (reads x1)
```
When Instruction 3 is in EX, Instruction 2 is in EX/MEM and Instruction 1 is in MEM/WB. Both stages write to `x1`. **The EX/MEM stage holds the newest architectural value!** Testing `ex_mem_rd` first guarantees that older values in `mem_wb_rd` never overwrite newer data.

### 2. Load-Use Stall Injection
```systemverilog
always_comb begin
    load_use_hazard = id_ex_mem_read && (id_ex_rd != 5'd0) &&
                      ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));
    if (load_use_hazard) begin
        stall_pc    = 1'b1; // Freeze PC
        stall_if_id = 1'b1; // Freeze Decode
        flush_id_ex = 1'b1; // Turn Execute into a NOP bubble
    end
end
```
When a load-use hazard is detected:
1. `stall_pc = 1` stops the PC register from fetching instruction $N+2$.
2. `stall_if_id = 1` retains the dependent instruction in Decode.
3. `flush_id_ex = 1` clears the control bits in `ares_pipe_id_ex`, injecting a bubble that executes as a harmless `NOP`.
One cycle later, the loaded data reaches the MEM/WB register and is forwarded directly to the ALU!

---

## G. Testbench Implementation

- Assembly Hazard Test Program: [`software/assembly/pipeline_hazards.s`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/software/assembly/pipeline_hazards.s)
- Machine Code Image: [`software/assembly/pipeline_hazards.hex`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/software/assembly/pipeline_hazards.hex)
- Cycle-Accurate Simulator: [`verification/golden_models/pipeline_sim.py`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/verification/golden_models/pipeline_sim.py)
- SystemVerilog Integration Testbench: [`tb/integration/ares_pipeline_tb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/tb/integration/ares_pipeline_tb.sv)

---

## H. Simulation Instructions

### Option 1: Running the Cycle-Accurate Python Pipeline Simulator
```powershell
python C:\Users\aryan\.gemini\antigravity\scratch\ARES-32\verification\golden_models\pipeline_sim.py
```

### Option 2: Running with Icarus Verilog
```powershell
cd C:\Users\aryan\.gemini\antigravity\scratch\ARES-32
powershell -File scripts/sim_pipeline.ps1
```

---

## I. Expected Output

```text
======================================================================
  ARES-32: Executing 5-Stage Pipelined Hardware Simulator
======================================================================

Execution finished in 40 clock cycles.
Total Load-Use Stalls Injected: 1 cycles
Total Branch/Jump Flushes:     2 events
======================================================================
Architectural Register File State:
  x01 = 0x0000000A (10) [Expected: 10]
  x02 = 0x00000014 (20) [Expected: 20]
  x03 = 0x0000001E (30) [Expected: 30 - Forwarded]
  x04 = 0x00000028 (40) [Expected: 40 - EX-to-EX Forwarded]
  x05 = 0x0000000A (10) [Expected: 10 - MEM-to-EX Forwarded]
  x06 = 0x00000028 (40) [Expected: 40 - Loaded from DMEM]
  x07 = 0x00000032 (50) [Expected: 50 - Post Load-Use Stall]
  x08 = 0x00000000 (0) [Expected: 0  - Flushed Branch Shadow]
  x09 = 0x00000000 (0) [Expected: 0  - Flushed Branch Shadow]
  x10 = 0x0000004D (77) [Expected: 77 - Branch Target Reached]
  x11 = 0x00000034 (52) [Expected: 52 - JAL Return PC+4]
  x12 = 0x00000000 (0) [Expected: 0  - Flushed JAL Shadow]
  x13 = 0x0000002A (42) [Expected: 42 - JAL Target Reached]

>> ALL PIPELINE HAZARD & FORWARDING ASSERTIONS PASSED! <<
======================================================================
```

---

## J. Common Mistakes and Debugging

1. **Forwarding from Register `x0`:** Forgetting to check `(ex_mem_rd != 0)` causes writes to `x0` (such as `addi x0, x1, 5`) to erroneously forward garbage values into subsequent instructions that read `x0`.
2. **Missing Priority in Forwarding Logic:** Checking `mem_wb` before `ex_mem` causes old, stale register values to override newly computed values.
3. **Flushing without Clearing Control Signals:** When inserting a stall bubble into `ID/EX`, failing to clear `reg_write` and `mem_write` causes the bubble to execute random writes to memory or registers!

---

## K. Internship Interview Questions

1. **Q:** *Why is data forwarding alone insufficient to eliminate all data hazards?*  
   **A:** In a Load-Use hazard, data is read from memory at the end of the MEM stage, but is needed by the subsequent instruction at the beginning of the EX stage. Forwarding cannot move data backwards in time, so a 1-cycle stall bubble is physically mandatory.
2. **Q:** *What is the difference between stalling and flushing in a pipeline?*  
   **A:** Stalling freezes the preceding pipeline stages (holding their current values) and inserts a bubble downstream. Flushing clears the pipeline registers (converting speculative instructions into `NOP`s) when a branch or jump redirects the Program Counter.
3. **Q:** *How does pipelining affect instruction latency versus instruction throughput?*  
   **A:** Pipelining slightly **increases individual instruction latency** (due to pipeline register clock-to-q delays and setup times), but dramatically **multiplies instruction throughput** ($F_{\max}$ increases by ~3x to 5x because clock period drops).

---

## L. Acceptance Criteria

- [x] All 4 pipeline registers (IF/ID, ID/EX, EX/MEM, MEM/WB) implemented in synthesizable SystemVerilog.
- [x] Data Forwarding Unit verified for EX-to-EX and MEM-to-EX RAW hazards.
- [x] Hazard Detection Unit accurately stalls for 1 cycle on Load-Use dependencies.
- [x] Branch and Jump mispredictions flush speculative instructions in IF/ID and ID/EX.
- [x] Cycle-accurate pipeline simulator verified passing 100% of hazard tests.
- [x] Integration testbench demonstrates verified retirement of all architectural registers.
