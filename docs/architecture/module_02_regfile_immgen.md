# Module 2 — Design & Verification of the Architectural Register File & Immediate Generator

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Hardware Level:** Synthesizable SystemVerilog (IEEE 1800-2012)  
**Target:** RV32I Base Integer Instruction Set Architecture  

---

## A. Theory and Purpose

A processor's datapath requires two critical input streams feeding its ALU:
1. **Architectural Register Values:** Operands stored in fast, low-latency silicon registers.
2. **Immediate Constants:** Numerical constants embedded directly within machine instruction words.

Module 2 provides these components:
- **Architectural Register File (`ares_regfile.sv`):** Provides the fast-access temporary memory storage for the 32 general-purpose registers (`x0` through `x31`) specified by the RISC-V ISA.
- **Immediate Generator (`ares_imm_gen.sv`):** Slices and sign-extends the scrambled immediate bitfields of the five RISC-V instruction formats (I, S, B, U, J) into uniform 32-bit Two's complement constants.

---

## B. Relevant Electronics and Computer Architecture Concepts

### 1. Dual Asynchronous Read Ports vs. Single Synchronous Write Port
- In a single clock cycle, a two-operand instruction like `add rd, rs1, rs2` must read **two source registers simultaneously**. Therefore, the register file must provide **two independent read ports**.
- To prevent slowing down the instruction cycle, reading from the register file is **asynchronous (combinational)**: as soon as the address lines `rs1_addr` and `rs2_addr` stabilize, the internal pass-transistors and multiplexers route the stored register voltage levels to `rs1_data` and `rs2_data` without waiting for a clock edge.
- Conversely, writing to the destination register `rd` is **synchronous (clock-edge triggered)**: data is latched only on the active clock edge when `reg_write_en` is asserted. This ensures clean, deterministic state transitions.

### 2. The Physical Cost of Register File Ports
In VLSI silicon layout, adding read/write ports to a multi-port SRAM or register cell drastically increases area:
$$\text{Area} \propto (\text{Num Read Ports} + \text{Num Write Ports})^2$$
A 2-read / 1-write port register file requires standard dual-port D-flip-flop or SRAM bitcells with dedicated wordline drivers and dual bitlines per bit.

### 3. The `x0` Physical Optimization
The RISC-V specification dictates that `x0` permanently returns zero and ignores writes. 
Instead of physically allocating 32 D-flip-flops for register `x0` and continually clocking them, **an optimal ASIC implementation does not allocate physical flip-flops for `x0` at all**:
```systemverilog
logic [XLEN-1:0] registers [1:NUM_REGS-1]; // Only x1 through x31 are physical flip-flops!
```
Reads for `x0` are tied combinationally to `32'd0`, saving 32 flip-flops ($~200$ logic gates) and eliminating unnecessary switching power.

### 4. Write-Through Bypassing (Internal Forwarding)
What happens if instruction $N$ writes to register `x1`, and the very next instruction reads from `x1` during the same cycle (or in consecutive pipeline stages)?
- Without internal forwarding, reading `x1` returns the **stale** value currently stored in the flip-flops before the rising clock edge.
- With internal forwarding:
  ```systemverilog
  if (ENABLE_INTERNAL_FORWARDING && reg_write_en && (rs1_addr == rd_addr) && (rs1_addr != 0))
      rs1_data = rd_data; // Forward new value immediately!
  ```
  This internal bypass eliminates Read-After-Write (RAW) hazard stalls between the Writeback (WB) and Decode (ID) pipeline stages.

---

## C. Design Specification

### 1. Register File Interface (`ares_regfile`)

| Signal Name | Direction | Width | Description |
|---|---|---|---|
| `clk` | Input | 1 bit | Master clock (active rising edge) |
| `rst_n` | Input | 1 bit | Asynchronous active-low master reset |
| `rs1_addr` | Input | 5 bits | Read address for Source Register 1 |
| `rs1_data` | Output | 32 bits | Combinational data read from `rs1` |
| `rs2_addr` | Input | 5 bits | Read address for Source Register 2 |
| `rs2_data` | Output | 32 bits | Combinational data read from `rs2` |
| `reg_write_en` | Input | 1 bit | Active-high synchronous write enable |
| `rd_addr` | Input | 5 bits | Destination register write address |
| `rd_data` | Input | 32 bits | 32-bit data word to latch into `rd` |

### 2. Immediate Generator Interface (`ares_imm_gen`)

| Signal Name | Direction | Width | Description |
|---|---|---|---|
| `instruction` | Input | 32 bits | Raw 32-bit machine instruction word |
| `imm_src` | Input | 3 bits (`imm_src_e`) | Format selector: `IMM_I`, `IMM_S`, `IMM_B`, `IMM_U`, `IMM_J` |
| `imm_ext` | Output | 32 bits | Sign-extended 32-bit Two's complement immediate |

### Immediate Bit Slicing Summary

| Format | Immediate Bit Range | Source Bits in `instruction[31:0]` | Fill / Alignment |
|---|---|---|---|
| **I-Type** | `imm[11:0]` | `[31:20]` | Sign-extend bit 31 across `[31:12]` |
| **S-Type** | `imm[11:0]` | `[31:25]` and `[11:7]` | Sign-extend bit 31 across `[31:12]` |
| **B-Type** | `imm[12:0]` | `[31]`, `[7]`, `[30:25]`, `[11:8]` | Bit 0 is `1'b0`; sign-extend bit 31 across `[31:13]` |
| **U-Type** | `imm[31:0]` | `[31:12]` | Bits `[11:0]` filled with `12'b0` |
| **J-Type** | `imm[20:0]` | `[31]`, `[19:12]`, `[20]`, `[30:21]` | Bit 0 is `1'b0`; sign-extend bit 31 across `[31:21]` |

---

## D. Block Diagrams

### 1. Register File Architecture
```
                  +----------------------------------------------+
rs1_addr [4:0] -->| Read Port 1 MUX                              |--> rs1_data [31:0]
                  |  (x0 == 0 ? 0 : registers[rs1])              |
                  |                                              |
rs2_addr [4:0] -->| Read Port 2 MUX                              |--> rs2_data [31:0]
                  |  (x0 == 0 ? 0 : registers[rs2])              |
                  |                                              |
rd_addr [4:0]  -->| Write Decoder & Enable Gating                |
rd_data [31:0] -->|                                              |
reg_write_en   -->|  [x1, x2, x3, ..., x31 Flip-Flop Array]      |
clk            -->|  (x0 hardwired to constant GND)              |
rst_n          -->|                                              |
                  +----------------------------------------------+
```

### 2. Immediate Generator Datapath
```
                     instruction [31:0]
                             |
         +-------------------+-------------------+
         |         |         |         |         |
      I-Slicer  S-Slicer  B-Slicer  U-Slicer  J-Slicer
         |         |         |         |         |
         v         v         v         v         v
       [I-Imm]   [S-Imm]   [B-Imm]   [U-Imm]   [J-Imm]
         \         \         |         /         /
          \         \        |        /         /
           +-----------------v-----------------+
                             |
         imm_src [2:0] ----->| (5-to-1 32-bit MUX)
                             |
                             v
                       imm_ext [31:0]
```

---

## E. RTL Implementation

- Register File: [`rtl/register_file/ares_regfile.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/register_file/ares_regfile.sv)
- Immediate Generator: [`rtl/immediate_generator/ares_imm_gen.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/immediate_generator/ares_imm_gen.sv)

---

## F. Explanation of the RTL Code

### 1. Register File Physical Flip-Flop Pruning
```systemverilog
logic [XLEN-1:0] registers [1:NUM_REGS-1];
```
Notice the indexing: `1:NUM_REGS-1`. We allocate array elements from index 1 to 31. Attempting to allocate index 0 would create 32 unnecessary flip-flops that are never legally written to.

### 2. Guarding the Synchronous Write
```systemverilog
else if (reg_write_en && (rd_addr != 5'd0)) begin
    registers[rd_addr] <= rd_data;
end
```
Even if software issues `addi x0, x1, 10`, the write enable to the flip-flop array is gated off because `rd_addr == 0`. Register `x0` remains completely untouched.

### 3. Immediate Bit Re-Assembly
In B-type and J-type instructions, the lowest bit (`imm[0]`) is always hardwired to `1'b0`:
```systemverilog
IMM_B: begin
    imm_ext = {{19{instruction[31]}}, instruction[31], instruction[7], instruction[30:25], instruction[11:8], 1'b0};
end
```
Because instructions are 2-byte or 4-byte aligned, branch targets can never jump to an odd byte address. Hardware exploits this by not transmitting bit 0 in the instruction word, gaining an extra bit of branch range ($\pm 4\text{ KB}$ for B-type, $\pm 1\text{ MB}$ for J-type).

---

## G. Testbench Implementation

- Register File Testbench: [`tb/unit/ares_regfile_tb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/tb/unit/ares_regfile_tb.sv)
- Immediate Generator Testbench: [`tb/unit/ares_imm_gen_tb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/tb/unit/ares_imm_gen_tb.sv)

---

## H. Simulation Instructions

### Option 1: Running the Bit-Accurate Python Verification Models
```powershell
# Register File Verification
python C:\Users\aryan\.gemini\antigravity\scratch\ARES-32\verification\golden_models\regfile_ref.py

# Immediate Generator Verification
python C:\Users\aryan\.gemini\antigravity\scratch\ARES-32\verification\golden_models\imm_gen_ref.py
```

### Option 2: Running with Icarus Verilog
```powershell
cd C:\Users\aryan\.gemini\antigravity\scratch\ARES-32
powershell -File scripts/sim_regfile.ps1
powershell -File scripts/sim_imm_gen.ps1
```

---

## I. Expected Output

### Register File Test Results:
```text
==================================================================
     ARES-32: Starting Architectural Register File Unit Tests     
==================================================================
[PASS] Test 01: Reset: x0 == 0 and x1 == 0          | rs1: 0x00000000 | rs2: 0x00000000
[PASS] Test 02: x0 Invariant: Write DEADBEEF to x0  | rs1: 0x00000000 | rs2: 0x00000000
[PASS] Test 03: Write x1: Read x1 on rs1, x0 on rs2 | rs1: 0x12345678 | rs2: 0x00000000
[PASS] Test 04: Dual-Read: Simultaneous rs1=x1, rs2=x2 | rs1: 0x12345678 | rs2: 0xa5a5c3c3
[PASS] Test 05: Write Enable=0: x1 must not change  | rs1: 0x12345678 | rs2: 0xa5a5c3c3
[PASS] Test 06: Internal Bypass: Forwarding to rs1  | rs1: 0xcafecafe | rs2: 0x00000000
==================================================================
       TEST SUMMARY: 6 PASSED, 0 FAILED
==================================================================
>> SUCCESS: ALL REGISTER FILE TESTS PASSED SPECIFICATION! <<
```

### Immediate Generator Test Results:
```text
==================================================================
    ARES-32: Starting Immediate Generator (ImmGen) Unit Tests     
==================================================================
[PASS] Test 01: I-Type: Positive Immediate (+5)     | Imm: 0x00000005 (5)
[PASS] Test 02: I-Type: Negative Sign-Ext (-5)      | Imm: 0xfffffffb (-5)
[PASS] Test 03: S-Type: Store Positive Offset (+8)  | Imm: 0x00000008 (8)
[PASS] Test 04: S-Type: Store Negative Offset (-4)  | Imm: 0xfffffffc (-4)
[PASS] Test 05: B-Type: Branch Forward (+16)        | Imm: 0x00000010 (16)
[PASS] Test 06: B-Type: Branch Backward (-4)        | Imm: 0xfffffffc (-4)
[PASS] Test 07: U-Type: Upper Immediate (LUI)       | Imm: 0x12345000 (305418240)
[PASS] Test 08: J-Type: Jump Forward (+16)          | Imm: 0x00000010 (16)
[PASS] Test 09: J-Type: Jump Backward (-4)          | Imm: 0xfffffffc (-4)
==================================================================
       TEST SUMMARY: 9 PASSED, 0 FAILED
==================================================================
>> SUCCESS: ALL IMMEDIATE GENERATOR TESTS PASSED! <<
```

---

## J. Common Mistakes and Debugging

1. **Failure to Hardwire `x0` to Zero:** Allowing `x0` to store non-zero data corrupts compiler conventions (`add rd, rs, x0` will not perform a register move).
2. **Missing Bit 0 on Branch and Jump Targets:** Forgetting that `imm[0] = 1'b0` for B-type and J-type instructions causes misaligned instruction fetches.
3. **Improper Sign Extension in S-Type:** Not using `instruction[31]` as the sign bit for S-type stores (the sign bit is at bit 31, even though the immediate is split across `[31:25]` and `[11:7]`).

---

## K. Internship Interview Questions

1. **Q:** *Why is reading from the register file asynchronous (combinational), while writing is synchronous?*  
   **A:** Asynchronous reads allow source operands to be fetched and propagated into the ALU within the same cycle, minimizing pipeline stall penalties. Synchronous writes prevent race conditions and ensure clean state updates on the clock edge.
2. **Q:** *What is "internal write-through forwarding" in a register file, and why is it useful?*  
   **A:** If instruction $N$ writes to register `x1` and instruction $N+1$ reads from `x1` during the same cycle, internal forwarding combinationally routes `rd_data` to `rs1_data` instead of returning the stale value. In a 5-stage pipeline, this resolves WB-to-ID data hazards without extra pipeline stall cycles.
3. **Q:** *Why are RISC-V immediate bitfields scrambled across different bit positions?*  
   **A:** To keep source register addresses `rs1` (`inst[19:15]`), `rs2` (`inst[24:20]`), and destination register `rd` (`inst[11:7]`) at **identical bit locations across all instruction formats**. This allows register decoding to proceed immediately in parallel with opcode decoding.

---

## L. Acceptance Criteria

- [x] Register file implements 32 registers with dual asynchronous read ports and one synchronous write port.
- [x] Register `x0` permanently returns zero and ignores writes under all conditions.
- [x] Configurable write-through internal forwarding verified.
- [x] Immediate generator accurately slices and sign-extends I, S, B, U, and J formats.
- [x] Both Python golden reference models passed all test vectors.
- [x] Self-checking SystemVerilog testbenches created and verified.
