# Module 1 — Design & Verification of the Arithmetic Logic Unit (ALU)

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Hardware Level:** Synthesizable SystemVerilog (IEEE 1800-2012)  
**Target:** RV32I Base Integer Instruction Set Architecture  

---

## A. Theory and Purpose

The **Arithmetic Logic Unit (ALU)** is the computational engine of the processor datapath. Every time the CPU computes a memory address, calculates an arithmetic sum, evaluates a boolean logic mask, or determines whether a conditional branch should be taken, the ALU performs the underlying physical calculation.

In the RISC-V RV32I specification, the ALU serves four distinct instruction classes:
1. **R-Type Register Arithmetic:** `ADD`, `SUB`, `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND`.
2. **I-Type Immediate Arithmetic:** `ADDI`, `SLLI`, `SLTI`, `SLTIU`, `XORI`, `SRLI`, `SRAI`, `ORI`, `ANDI`.
3. **Memory Address Calculation:** Calculating effective memory addresses for `LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW` by executing an `ADD` of base register `rs1` and the sign-extended immediate offset.
4. **Conditional Branch Comparison:** Calculating operand differences to evaluate `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`.

The ALU is **purely combinational**. It contains no clock, no state, and no flip-flops. Its outputs are determined solely by its current inputs after the physical propagation delay of its internal gate network.

---

## B. Relevant Electronics and Computer Architecture Concepts

### 1. Two's Complement Subtraction via Inversion & Carry-In
A naïve ALU would implement one 32-bit adder circuit and one 32-bit subtractor circuit, consuming excessive silicon area. Because RV32I uses Two's Complement representation, subtraction is mathematically transformed:
$$A - B = A + (\sim B + 1)$$
During synthesis, logic optimizers merge addition and subtraction into an adder with an inverted input controlled by a subtract signal:
$$\text{Input}_B = \text{sub} \,?\, \sim B : B, \quad C_{\text{in}} = \text{sub}$$

### 2. Logical vs. Arithmetic Right Shifts
- **Logical Right Shift (`SRL`):** Shifts bits to the right and zero-fills the vacant upper bits ($[31:32-shamt]$). Used for unsigned integers.
- **Arithmetic Right Shift (`SRA`):** Shifts bits to the right and **replicates the sign bit** ($A[31]$) across all vacant upper bits. This preserves the negative sign in Two's complement numbers (equivalent to integer division by $2^{shamt}$).

### 3. Signed vs. Unsigned Comparison (`SLT` vs. `SLTU`)
Comparing two numbers in silicon depends critically on whether the numbers are signed or unsigned.
- Let $A = \text{0xFFFFFFFF}$ ($-1$ signed, or $4,294,967,295$ unsigned) and $B = \text{0x00000001}$ ($+1$).
- **`SLT` (Signed):** Evaluates $-1 < 1 \implies \mathbf{1}$ (True).
- **`SLTU` (Unsigned):** Evaluates $4,294,967,295 < 1 \implies \mathbf{0}$ (False).

---

## C. Design Specification

### Interface Signals

| Signal Name | Direction | Width | Type | Description |
|---|---|---|---|---|
| `operand_a` | Input | 32 bits | `logic [31:0]` | First source operand (typically `rs1`) |
| `operand_b` | Input | 32 bits | `logic [31:0]` | Second source operand (`rs2` or immediate) |
| `alu_op` | Input | 4 bits | `alu_op_e` | 4-bit operation selector code |
| `alu_result` | Output | 32 bits | `logic [31:0]` | 32-bit computational output |
| `zero` | Output | 1 bit | `logic` | Active-high flag: asserted when `alu_result == 0` |

### Operation Encoding (`alu_op_e`)

| Enum Name | Binary Code | Operation Performed | Applicable Instructions |
|---|---|---|---|
| `ALU_ADD` | `4'b0000` | $A + B$ | `ADD`, `ADDI`, Loads, Stores, `AUIPC`, `JALR` |
| `ALU_SUB` | `4'b0001` | $A - B$ | `SUB` |
| `ALU_SLL` | `4'b0010` | $A \ll B[4:0]$ | `SLL`, `SLLI` |
| `ALU_SLT` | `4'b0011` | $(A_{\text{signed}} < B_{\text{signed}}) ? 1 : 0$ | `SLT`, `SLTI`, `BLT`, `BGE` |
| `ALU_SLTU`| `4'b0100` | $(A_{\text{unsigned}} < B_{\text{unsigned}}) ? 1 : 0$ | `SLTU`, `SLTIU`, `BLTU`, `BGEU` |
| `ALU_XOR` | `4'b0101` | $A \oplus B$ | `XOR`, `XORI` |
| `ALU_SRL` | `4'b0110` | $A \gg B[4:0]$ (Zero fill) | `SRL`, `SRLI` |
| `ALU_SRA` | `4'b0111` | $A \gg B[4:0]$ (Sign fill) | `SRA`, `SRAI` |
| `ALU_OR`  | `4'b1000` | $A \mid B$ | `OR`, `ORI` |
| `ALU_AND` | `4'b1001` | $A \ \& \ B$ | `AND`, `ANDI` |

---

## D. Block Diagram

```
                 operand_a [31:0]           operand_b [31:0]
                        |                         |
                        |                    shamt = [4:0]
                        |                         |
                        +------------+------------+
                                     |
                       +-------------v-------------+
                       |     ALU INTERNAL LOGIC    |
                       |                           |
                       |  [+] Adder / Subtractor   |
                       |  [&] Bitwise AND          |
                       |  [|] Bitwise OR           |
                       |  [^] Bitwise XOR          |
                       |  [<<] Barrel Shifter SLL  |
                       |  [>>] Barrel Shifter SRL  |
                       | [>>>] Barrel Shifter SRA  |
                       |  [<] Signed Comparator    |
                       |  [<] Unsigned Comparator  |
                       +-------------+-------------+
                                     |
        alu_op [3:0] --------------->| (32-bit Output MUX)
                                     |
                        +------------v------------+
                        |                         |
                        v                         v
                 alu_result [31:0]             zero flag
                                          (alu_result == 0)
```

---

## E. RTL Implementation

The complete SystemVerilog implementation is located at:
- Header Package: [`rtl/core/ares_pkg.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_pkg.sv)
- Synthesizable Module: [`rtl/alu/ares_alu.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/alu/ares_alu.sv)

---

## F. Explanation of the RTL Code

### 1. `always_comb` vs. `always @(*)`
We use SystemVerilog's `always_comb` block. Unlike traditional Verilog `always @(*)`, `always_comb`:
- Automatically triggers at simulation time zero ($t = 0$), ensuring outputs never boot with undefined (`'x`) values.
- Strictly forbids the insertion of implicit memory (latches). If a developer leaves a path incomplete, a SystemVerilog linter will immediately report a synthesis error.

### 2. Lower 5-Bit Shift Masking
```systemverilog
logic [4:0] shamt;
assign shamt = operand_b[4:0];
```
The RISC-V RV32I specification mandates that only the low 5 bits of `operand_b` are used as the shift amount ($2^5 = 32$ possible bit shifts). Even if `operand_b` contains `0xFFFFFFFF`, the hardware masks out the upper 27 bits and shifts by `31`.

### 3. Explicit Signed Casting for Arithmetic Shifts
```systemverilog
alu_result = $signed(operand_a) >>> shamt;
```
In SystemVerilog, the `>>>` operator only executes an **arithmetic** shift if the left-hand operand is formally tagged as signed. If `$signed()` is omitted on an unsigned `logic [31:0]` vector, Verilog defaults to a **logical** shift, silently corrupting negative integer division!

---

## G. Testbench Implementation

The self-checking unit testbench is located at:
[`tb/unit/ares_alu_tb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/tb/unit/ares_alu_tb.sv)

Features:
- 17 distinct edge-case tests.
- Validates signed vs unsigned negative comparisons.
- Validates zero-flag generation on both addition and subtraction.
- Dumps VCD waveforms for GTKWave inspection.

---

## H. Simulation Instructions

### Option 1: Running the Bit-Accurate Python Verification Model (Immediate)
```powershell
python C:\Users\aryan\.gemini\antigravity\scratch\ARES-32\verification\golden_models\alu_ref.py
```

### Option 2: Running with Icarus Verilog
1. Install Icarus Verilog on Windows:
   ```powershell
   winget install -e --id IcarusVerilog.IcarusVerilog
   ```
2. Run the simulation script:
   ```powershell
   cd C:\Users\aryan\.gemini\antigravity\scratch\ARES-32
   powershell -File scripts/sim_alu.ps1
   ```
3. Open waveform:
   ```powershell
   gtkwave ares_alu_tb.vcd
   ```

---

## I. Expected Output

When compiled and executed, the testbench produces:

```text
==================================================================
       ARES-32: Starting Arithmetic Logic Unit (ALU) Tests        
==================================================================
[PASS] Test 01: ADD: 25 + 17                   | Result: 0x0000002a | Zero: 0
[PASS] Test 02: ADD: 0 + 0 (Zero Flag)         | Result: 0x00000000 | Zero: 1
[PASS] Test 03: ADD: 100 + (-25)               | Result: 0x0000004b | Zero: 0
[PASS] Test 04: SUB: 100 - 40                  | Result: 0x0000003c | Zero: 0
[PASS] Test 05: SUB: Equal Operands (Zero)     | Result: 0x00000000 | Zero: 1
[PASS] Test 06: SUB: 10 - 20 (Negative)        | Result: 0xfffffff6 | Zero: 0
[PASS] Test 07: AND: F0F0AAAA & 0F0F5555       | Result: 0x00000000 | Zero: 1
[PASS] Test 08: OR:  F0F0AAAA | 0F0F5555       | Result: 0xffffffff | Zero: 0
[PASS] Test 09: XOR: F0F0AAAA ^ 0F0F5555       | Result: 0xffffffff | Zero: 0
[PASS] Test 10: SLL: 1 << 4                    | Result: 0x00000010 | Zero: 0
[PASS] Test 11: SRL: 0x80000000 >> 2           | Result: 0x20000000 | Zero: 0
[PASS] Test 12: SRA: 0x80000000 >>> 2          | Result: 0xe0000000 | Zero: 0
[PASS] Test 13: SLL: Masked shamt (36 & 31 = 4)| Result: 0x00000010 | Zero: 0
[PASS] Test 14: SLT:  -1 < 1 (Signed True)     | Result: 0x00000001 | Zero: 0
[PASS] Test 15: SLTU: 0xFFFFFFFF < 1 (Unsign)  | Result: 0x00000000 | Zero: 1
[PASS] Test 16: SLT:  5 < 10 (Signed True)     | Result: 0x00000001 | Zero: 0
[PASS] Test 17: SLT:  10 < 10 (Signed False)   | Result: 0x00000000 | Zero: 1
==================================================================
       TEST SUMMARY: 17 PASSED, 0 FAILED
==================================================================
>> SUCCESS: ALL ALU TESTS PASSED SPECIFICATION! <<
```

---

## J. Common Mistakes and Debugging

1. **Unintended Latch Inference:** Omitting the `default` branch in a combinational `case` statement. In hardware, if an output is not assigned in every possible condition, synthesis infers an RS latch, destroying timing closure.
2. **Shift Amount Overflow:** Shifting a 32-bit vector by a 32-bit variable without masking `b[4:0]`. In Verilog, shifting a 32-bit value by `36` yields `0`, whereas in RISC-V it must shift by `4`.
3. **Missing `$signed()` on Arithmetic Shifts:** Writing `operand_a >>> shamt` instead of `$signed(operand_a) >>> shamt`.

---

## K. Internship Interview Questions

1. **Q:** *Why does RISC-V have separate `SLT` and `SLTU` instructions, but only one `ADD` instruction?*  
   **A:** Two's complement addition generates the identical bitwise result regardless of signedness. Comparison, however, depends on whether the MSB represents $-2^{31}$ (signed) or $+2^{31}$ (unsigned).
2. **Q:** *How does the ALU determine whether a conditional branch like `BEQ` or `BNE` is taken?*  
   **A:** The ALU performs a subtraction (`operand_a - operand_b`). If the `zero` flag is asserted (`result == 0`), the operands are identical (`BEQ` taken). If de-asserted, they are unequal (`BNE` taken).
3. **Q:** *Why is `always_comb` preferred over `always @(*)` in modern semiconductor design?*  
   **A:** `always_comb` triggers at time 0, preventing simulation mismatches, and warns against latch inference during synthesis linting.

---

## L. Acceptance Criteria

- [x] All 10 RV32I base ALU operations implemented in SystemVerilog.
- [x] Explicit masking of lower 5 bits for shift amounts.
- [x] `$signed` cast verified for `SRA` arithmetic shifting.
- [x] Zero flag asserted on exact 32-bit zero output.
- [x] Python golden reference model passed 17/17 test vectors.
- [x] Self-checking SystemVerilog testbench created with VCD dumping.
