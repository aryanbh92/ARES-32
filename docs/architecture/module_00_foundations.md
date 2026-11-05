# Module 0 — Foundations of Processor Design
**Author:** ARES-32 Architecture & Verification Team  
**Prerequisites:** Basic familiarity with logic gates (AND, OR, NOT)  
**Target:** Semiconductor Hardware Engineering & Processor Architecture Fundamentals  

---

## 1. What a Processor Actually Does

At its physical essence, a central processing unit (CPU) is a deterministic finite-state machine (FSM) implemented in silicon. It has one fundamental responsibility: **repeatedly read binary instructions from memory, interpret them, mutate internal state (registers or memory), and compute the memory address of the subsequent instruction.**

A processor operates in a perpetual, synchronized heartbeat known as the **Instruction Cycle**:
1. **Fetch (IF):** Read the 32-bit machine word stored at the memory location designated by the Program Counter ($PC$).
2. **Decode (ID):** Parse the bitfields of the fetched instruction, route register specifiers to the register file, and configure control lines.
3. **Execute (EX):** Perform arithmetic, logical, or address calculation operations via the Arithmetic Logic Unit (ALU).
4. **Memory Access (MEM):** If the instruction is a Load or Store, read from or write to the data memory subsystem.
5. **Write-Back (WB):** Commit the computational result or loaded data back into the architectural register file.

```
+-------------------------------------------------------------------------+
|                         THE INSTRUCTION LIFECYCLE                       |
|                                                                         |
|   +-------+        +--------+        +---------+        +---------+     |
|   | FETCH |  --->  | DECODE |  --->  | EXECUTE |  --->  | MEMORY  |     |
|   +-------+        +--------+        +---------+        +---------+     |
|       ^                                                      |          |
|       |                                                      v          |
|       +----------------- WRITE-BACK <------------------------+          |
+-------------------------------------------------------------------------+
```

Every program—from an operating system kernel to a browser—is decomposed by a compiler into this sequence of machine instructions.

---

## 2. What Happens Inside a CPU When an Instruction Executes

To an electrical engineer, an instruction is not an abstract concept: it is a **pattern of stable electrical voltage levels** driving CMOS transistor gates.

In modern CMOS (Complementary Metal-Oxide-Semiconductor) logic:
- A binary **`1`** is represented by a high supply voltage $V_{DD}$ (e.g., $1.8\text{ V}, 1.2\text{ V}$, or $0.8\text{ V}$).
- A binary **`0`** is represented by ground potential ($V_{SS} = 0\text{ V}$).

When an instruction like `add x3, x1, x2` executes:
1. **Clock Edge Transition:** The rising edge of the master clock latches a new address into the $PC$ register.
2. **Propagation Through SRAM:** Address lines charge and discharge bitlines inside the Instruction Memory. After the read access delay, 32 output pins stabilize to voltage levels representing the binary machine code `0x002081B3`.
3. **Transistor Switching in Decoder:** The instruction bits fan out across silicon traces. Combinational logic gates (NAND, NOR, inverters) evaluate the opcode (`0110011`), funct3 (`000`), and funct7 (`0000000`). Within picoseconds, the decoder drives control wires:
   - `RegWrite` line transitions to $V_{DD}$ (active high).
   - `ALUSrc` line stays at $0\text{ V}$ (selects register input, not immediate).
   - `ALUControl` bus settles to `0000` (ADD operation).
4. **Register File Read:** Bit ranges `[19:15]` (address of `x1`) and `[24:20]` (address of `x2`) select pass-transistors in the register file. Wordlines activate, placing the 32-bit stored charges onto internal read buses.
5. **ALU Computation:** The 64 bits (32 from `x1`, 32 from `x2`) arrive at the ALU adder circuit. Carry bits propagate from bit 0 to bit 31 through logic gates, charging capacitive nodes along the critical path.
6. **Clock Edge Latching (State Mutation):** At the next rising clock edge, the ALU sum bus is latched into the D-flip-flops representing architectural register `x3`. The machine has advanced to its next discrete state.

---

## 3. RISC versus CISC Architectures

In the 1970s, memory was slow and expensive. Computer designers created **CISC (Complex Instruction Set Computer)** architectures (such as x86 and VAX) to maximize the amount of work performed per instruction. CISC instructions have variable lengths, complex addressing modes, and can read memory, compute an operation, and write back to memory all within a single instruction (e.g., `ADD [EAX], EBX`).

By the 1980s, computer architects (pioneered by John Hennessy and David Patterson) recognized that:
- Compilers rarely generated complex instructions.
- Variable-length instructions made hardware decoding difficult, irregular, and power-hungry.
- Multi-cycle complex instructions made high-frequency pipelining nearly impossible.

This gave rise to **RISC (Reduced Instruction Set Computer)**:

| Architectural Property | CISC (e.g., x86-64) | RISC (e.g., RISC-V, ARM) |
|---|---|---|
| **Instruction Length** | Variable (1 to 15 bytes) | Fixed (standard 32 bits) |
| **Instruction Formats** | Dozens of irregular layouts | 6 highly orthogonal formats |
| **Memory Access** | Allowed in computational instructions (`ADD [mem], reg`) | Strictly **Load/Store Architecture** (only `LOAD`/`STORE` touch memory) |
| **Silicon Area** | Large decoders, microcode ROMs | Minimal decoder area, maximized space for registers/caches |
| **Pipeline Feasibility** | Extremely complex; requires splitting instructions into micro-ops ($\mu$-ops) | Clean, deterministic 5-stage or super-scalar pipelines |
| **Compiler Burden** | Simpler compiler, complex hardware | Smart compiler, streamlined hardware |

**The Load/Store Principle:** In RISC-V, arithmetic operations **never** operate directly on memory. You must explicitly load memory contents into registers, perform the computation between registers, and explicitly store the result back to memory.

---

## 4. What an ISA Is: Interface versus Microarchitecture

One of the most vital distinctions in semiconductor engineering is the boundary between **Architecture (ISA)** and **Microarchitecture**.

```
+--------------------------------------------------------------------------+
|                               SOFTWARE                                   |
|                  C / C++, Rust, Python, Linux OS                         |
+--------------------------------------------------------------------------+
                                     |
                                     v
+==========================================================================+
|         INSTRUCTION SET ARCHITECTURE (ISA) - THE CONTRACT                |
|  • 32 Registers (x0-x31)     • Instruction Formats (R, I, S, B, U, J)   |
|  • Memory Address Space      • Exact bit behavior of ADD, SUB, etc.     |
+==========================================================================+
                                     |
           +-------------------------+-------------------------+
           |                                                   |
           v                                                   v
+-----------------------+                           +----------------------+
|  MICROARCHITECTURE A  |                           | MICROARCHITECTURE B  |
|  Single-Cycle Core    |                           | 5-Stage Pipelined    |
|  Low frequency        |                           | High frequency       |
|  1 CPI                |                           | Forwarding + Hazards |
+-----------------------+                           +----------------------+
```

- **The ISA (Instruction Set Architecture):** The programmer-visible specification. It is an abstract contract that defines:
  - What registers exist (`x0` through `x31`).
  - What instructions do (`ADDI rd, rs1, imm` adds the sign-extended 12-bit immediate to `rs1` and stores it in `rd`).
  - How memory is addressed and how exceptions behave.
  - *The ISA specifies WHAT the hardware must do.*
- **Microarchitecture:** The physical implementation in RTL (Verilog/SystemVerilog).
  - You can implement the exact same RV32I ISA as a single-cycle CPU, a multi-cycle CPU, an in-order 5-stage pipeline, or an out-of-order 8-wide superscalar beast.
  - All of them run the exact same binary code, but have vastly different clock speeds, power dissipation, IPC (instructions per cycle), and silicon area.
  - *The Microarchitecture specifies HOW the hardware does it.*

---

## 5. RISC-V Architecture Overview

**RISC-V** (pronounced "risk-five") was created in 2010 at UC Berkeley. Unlike proprietary ISAs (ARM, x86), RISC-V is an **open-standard ISA** governed by RISC-V International. Anyone can implement a RISC-V core without paying royalties or licensing fees.

### 5.1 Modular Structure
RISC-V is organized as a lean mandatory base integer ISA with optional standard extensions:
- **RV32I / RV64I:** Base Integer ISA (32-bit or 64-bit). Contains only 40 core integer instructions—sufficient to build a complete operating system and C compiler.
- **M Extension:** Standard extension for Integer Multiplication and Division.
- **A Extension:** Atomic Memory Operations (for multi-core synchronization primitives).
- **F / D Extensions:** Single- and Double-precision IEEE 754 Floating-Point.
- **C Extension:** Compressed 16-bit instructions (increases code density).
- **Zicsr:** Control and Status Register instructions (system registers, timers, performance counters).

**ARES-32 begins with RV32I.**

### 5.2 Architectural Registers
An RV32I core provides **32 general-purpose registers**, designated `x0` through `x31`. Each register is 32 bits wide.

| Register | ABI Name | Standard Role | Preservation Rule |
|---|---|---|---|
| `x0` | `zero` | **Hardwired constant zero.** Reads always return 0; writes are discarded. | Constant |
| `x1` | `ra` | Return address (saved by function calls) | Caller-saved |
| `x2` | `sp` | Stack pointer | Callee-saved |
| `x3` | `gp` | Global pointer | — |
| `x4` | `tp` | Thread pointer | — |
| `x5`–`x7` | `t0`–`t2` | Temporaries | Caller-saved |
| `x8` | `s0` / `fp` | Saved register / Frame pointer | Callee-saved |
| `x9` | `s1` | Saved register | Callee-saved |
| `x10`–`x11` | `a0`–`a1` | Function arguments / Return values | Caller-saved |
| `x12`–`x17` | `a2`–`a7` | Function arguments | Caller-saved |
| `x18`–`x27` | `s2`–`s11` | Saved registers | Callee-saved |
| `x28`–`x31` | `t3`–`t6` | Temporaries | Caller-saved |
| `PC` | `pc` | Program Counter (stores the address of the current instruction) | Unprivileged State |

> [!IMPORTANT]
> **The `x0` Invariant:** The zero register is one of the most brilliant simplifications in RISC-V:
> - No dedicated `NOP` instruction is needed: `NOP` is simply encoded as `addi x0, x0, 0` (`0x00000013`).
> - No dedicated `MOV rd, rs` instruction is needed: `add rd, rs, x0`.
> - No dedicated `NEG rd, rs` instruction is needed: `sub rd, x0, rs`.

---

## 6. Binary and Hexadecimal Representation

Digital hardware understands only base-2 (bits). Humans communicate in base-16 (hexadecimal) because four binary digits map exactly to one hexadecimal digit:
$$2^4 = 16 \implies 4\text{ bits} = 1\text{ hex character}$$

```
Binary:      0000 0001 0010 0011 0100 0101 0110 0111 1000 1001 1010 1011 1100 1101 1110 1111
Hexadecimal:    0    1    2    3    4    5    6    7    8    9    A    B    C    D    E    F
```

- **Byte:** 8 bits ($2\text{ hex characters}$, range $0\text{x}00$ to $0\text{xFF}$).
- **Halfword:** 16 bits ($4\text{ hex characters}$, range $0\text{x}0000$ to $0\text{xFFFF}$).
- **Word:** 32 bits ($8\text{ hex characters}$, range $0\text{x}00000000$ to $0\text{xFFFFFFFF}$).

### Endianness: Little-Endian
RISC-V uses **Little-Endian** byte ordering in memory. The **least significant byte (LSB)** is stored at the lowest byte memory address.

Example: Store 32-bit word `0x12345678` into byte address `0x1000`:
- Address `0x1000`: `0x78` (LSB)
- Address `0x1001`: `0x56`
- Address `0x1002`: `0x34`
- Address `0x1003`: `0x12` (MSB)

---

## 7. Signed and Unsigned Arithmetic

In digital hardware, a bus of 32 wires can represent:
- **Unsigned Integer:** Values from $0$ to $2^{32} - 1$ ($0$ to $4,294,967,295$).
- **Signed Integer:** Values from $-2^{31}$ to $+2^{31} - 1$ ($-2,147,483,648$ to $+2,147,483,647$).

The hardware adder **does not know or care** whether bits are signed or unsigned. A standard binary adder calculates:
$$S = A + B$$
using the exact same logic gates for both signed and unsigned values! The distinction exists only in:
1. How comparison instructions evaluate inequalities (`SLT` signed vs. `SLTU` unsigned).
2. How bit shifts treat the upper bits (`SRL` logical right shift fills with zeros; `SRA` arithmetic right shift replicates the sign bit).
3. How overflow is interpreted by the software.

---

## 8. Two's Complement Representation

The universal standard for representing signed integers in computer hardware is **Two's Complement**.

### 8.1 Why Two's Complement?
In sign-magnitude or one's complement systems:
- There are two representations of zero ($+0$ and $-0$), requiring extra hardware comparison logic.
- Subtraction requires a separate subtraction circuit or an end-around carry.

In **Two's Complement**:
- There is exactly **one zero** (`00...00`).
- Subtraction is mathematically identical to adding the negated value:
$$A - B = A + (-B) = A + (\sim B + 1)$$
This means **a single adder circuit handles both addition and subtraction**, simply by inverting input $B$ and setting the carry-in bit ($C_{\text{in}}$) to $1$!

### 8.2 Two's Complement Negation Formula
To negate any binary number:
1. Invert all bits (bitwise NOT, one's complement).
2. Add $1$.

$$\text{Negate}(X) = \sim X + 1$$

*Example (8-bit signed math):* Represent $+5$ and find $-5$:
- $+5$ in binary: `0000 0101`
- Invert bits: `1111 1010`
- Add 1: `1111 1011` (this is $-5$)

Let us verify: $5 + (-5)$:
```
    0000 0101   (+5)
  + 1111 1011   (-5)
  -----------
  1 0000 0000   (= 0, carry-out bit 8 is discarded in 8-bit registers)
```

### 8.3 Sign Extension versus Zero Extension
When widening an immediate value (e.g., converting a 12-bit immediate from an `addi` instruction into a 32-bit ALU input):
- **Zero Extension (Unsigned):** Fill the upper 20 bits with zeros:
  - Input (12-bit): `0x805` (`1000 0000 0101`)
  - Zero-Extended: `0x00000805` (`0000 ... 1000 0000 0101`)
- **Sign Extension (Signed):** Replicate the most significant bit (MSB, bit 11) across all upper 20 bits to preserve the negative value:
  - Input (12-bit): `0x805` (MSB is `1`, meaning it represents a negative number)
  - Sign-Extended: `0xFFFFF805` (`1111 ... 1000 0000 0101`)

### 8.4 Arithmetic Overflow
Arithmetic overflow occurs when the true mathematical result of an operation falls outside the representable range of the $N$-bit register:
- **Unsigned Overflow:** Occurs when addition produces a carry out of the MSB ($C_{\text{out}} = 1$).
- **Signed Overflow:** Occurs when:
  - Positive + Positive yields a Negative result.
  - Negative + Negative yields a Positive result.
  - In hardware logic, signed overflow $V$ is detected cleanly by comparing the carry into the sign bit ($C_{N-1}$) with the carry out of the sign bit ($C_N$):
  $$V = C_{\text{in\_MSB}} \oplus C_{\text{out\_MSB}}$$

---

## 9. Combinational versus Sequential Circuits

Digital circuits fall into two distinct domains:

```
+-------------------------------------------------------------------------+
|                       COMBINATIONAL VS SEQUENTIAL                       |
|                                                                         |
|      COMBINATIONAL LOGIC                     SEQUENTIAL LOGIC           |
|    +---------------------+                +---------------------+       |
|    | Inputs ---> Outputs |                | Inputs ---> Logic   |       |
|    +---------------------+                +---------+-----------+       |
|    • No memory or clock                   |         | Memory    |       |
|    • Outputs depend ONLY on               |         v (Flops)   |       |
|      current inputs                       | Clock -> State Reg  |       |
|    • Examples: Adders, MUX, Decoders      +---------------------+       |
+-------------------------------------------------------------------------+
```

### Combinational Logic:
- Contains no internal memory.
- Outputs are pure mathematical functions of the present inputs (after an inherent physical propagation delay $t_{\text{pd}}$).
- **Primary rule:** Never create feedback loops in combinational logic; doing so produces oscillatory circuits or unstable latches.
- Examples: ALU, multiplexers, immediate decoders, priority encoders.

### Sequential Logic:
- Contains memory elements (flip-flops, registers).
- Outputs depend on both present inputs and the stored historical state.
- Driven by a periodic clock signal.
- Examples: Program Counter, Register File, pipeline staging registers.

---

## 10. Logic Gates, Multiplexers, and Adders

### 10.1 Multiplexers (MUX)
A multiplexer is a digitally controlled routing switch. An $N$-to-$1$ MUX selects one of $N$ data inputs and forwards it to a single output based on control select lines.

A 2-to-1 32-bit MUX equation:
$$\text{Output} = \text{Sel} \,?\, B : A$$
In hardware:
$$\text{Out}[i] = (\sim\text{Sel} \cdot A[i]) + (\text{Sel} \cdot B[i])$$

MUXes form the backbone of the processor datapath: they select whether the second ALU operand comes from a register or an immediate, or whether the next PC comes from $PC + 4$ or a branch target.

### 10.2 The Binary Full Adder
A 1-bit Full Adder computes the sum of two operand bits $A$ and $B$, plus a carry input $C_{\text{in}}$:
- **Sum ($S$):** $S = A \oplus B \oplus C_{\text{in}}$
- **Carry Out ($C_{\text{out}}$):** $C_{\text{out}} = (A \cdot B) + (C_{\text{in}} \cdot (A \oplus B))$

```
           A -----\
                   XOR -----\
           B -----/          XOR -----> Sum
                      Cin --/

           (A AND B) -------------\
                                   OR -----> Cout
           (Cin AND (A XOR B)) ---/
```

### 10.3 32-bit Ripple-Carry Adder vs. Carry-Lookahead Adder
- **Ripple-Carry Adder (RCA):** Chain 32 full adders together, where $C_{\text{out}}$ of bit $i$ feeds $C_{\text{in}}$ of bit $i+1$.
  - Advantage: Smallest silicon area.
  - Disadvantage: Extremely slow! The carry bit must "ripple" through 32 consecutive gate stages before bit 31 sum is valid. Propagation delay is $O(N)$.
- **Carry-Lookahead Adder (CLA):** Calculates generate ($G_i = A_i \cdot B_i$) and propagate ($P_i = A_i \oplus B_i$) signals simultaneously, computing multi-bit carries using tree logic in $O(\log N)$ delay.

---

## 11. Flip-Flops and Registers

### 11.1 The D-Flip-Flop (DFF)
A D-flip-flop is an edge-triggered storage element. It samples the input $D$ precisely on the active clock transition (typically rising edge) and transfers that value to output $Q$, holding it constant until the next active edge.

A master-slave D-flip-flop is built using two back-to-back transparent latches controlled by inverted clock phases:
1. When $\text{Clock} = 0$: The Master latch is open (samples $D$), Slave latch is closed (holds previous $Q$).
2. When $\text{Clock} = 1$: The Master latch closes (freezes sampled value), Slave latch opens (drives frozen value to $Q$).

```
           +--------------+      +--------------+
D -------->| Master Latch |----->| Slave  Latch |--------> Q
           | (Transparent |      | (Transparent |
CLK ------>|  when CLK=0) |  +-->|  when CLK=1) |
   |       +--------------+  |   +--------------+
   +---[NOT]-----------------+
```

### 11.2 Registers
A **32-bit register** is simply an array of 32 D-flip-flops sharing a common clock and common write-enable line. When `WriteEnable = 1`, all 32 flip-flops update on the rising clock edge. When `WriteEnable = 0`, they retain their stored values.

---

## 12. Clock Cycles, Timing Analysis, and Metastability

Hardware is bound by the laws of physics. Electrical signals travel through silicon at approximately $150\text{ mm/ns}$ (about half the speed of light in vacuum), and charging parasitic wire capacitances takes finite time.

```
Clock     ____/‾‾‾‾‾‾‾‾\________/‾‾‾‾‾‾‾‾\________
              ^                 ^
              |<- Clock Period->|
              |<--- T_clk ----->|

Data IN   -------\===================/------------
                  |<--t_setup->|<t_hold>|
                               ^
                          Active Clock Edge
```

### 12.1 Timing Parameters
For any flip-flop to reliably capture data:
1. **Clock-to-Q Delay ($t_{\text{cq}}$):** The time required after the rising clock edge for the output $Q$ to become stable.
2. **Propagation Delay ($t_{\text{comb}}$):** The time required for signals to travel through the combinational logic (e.g., ALU, multiplexers) connecting flip-flop A to flip-flop B.
3. **Setup Time ($t_{\text{setup}}$):** The minimum time that data input $D$ must remain **stable before** the rising clock edge.
4. **Hold Time ($t_{\text{hold}}$):** The minimum time that data input $D$ must remain **stable after** the rising clock edge.

### 12.2 Setup Timing Equation and Maximum Operating Frequency
For a digital circuit to function without timing errors, the clock period $T_{\text{clk}}$ must be long enough for the slowest signal to propagate:
$$T_{\text{clk}} \ge t_{\text{cq}} + t_{\text{comb(max)}} + t_{\text{setup}}$$

The **Maximum Operating Frequency ($F_{\max}$)** is:
$$F_{\max} = \frac{1}{T_{\text{clk(min)}}} = \frac{1}{t_{\text{cq}} + t_{\text{comb(max)}} + t_{\text{setup}}}$$

- **Setup Slack:** Slack is the safety margin. $\text{Slack} = T_{\text{clk}} - (t_{\text{cq}} + t_{\text{comb}} + t_{\text{setup}})$. If Slack is negative, the circuit fails timing!
- **The Critical Path:** The longest combinational path in the processor. The critical path dictates the maximum clock speed of the entire chip.

### 12.3 Metastability
If an input signal transitions inside the forbidden setup/hold window ($t_{\text{setup}} + t_{\text{hold}}$), the flip-flop can enter a **metastable state**—an oscillatory or intermediate voltage state between logic 0 and logic 1. The flip-flop may take an unpredictable time to settle, outputting corrupt data and crashing the processor. This is why asynchronous external inputs (like reset buttons) must always pass through a **two-flip-flop synchronizer**.

---

## 13. Arithmetic Logic Unit (ALU) Architecture

The ALU is the computational core of the datapath. It accepts two 32-bit operands ($A$ and $B$) and an ALU Control code, generating a 32-bit result and status flags.

```
                   Operand A [31:0]    Operand B [31:0]
                          \                  /
                           \                /
                            +--------------+
      ALU_Control [3:0] --->|     ALU      |
                            +--------------+
                                   |   \
                                   |    \---> Zero Flag
                                   v
                             Result [31:0]
```

### Standard RV32I ALU Operations:
1. **ADD / SUB:** $A + B$ or $A - B$.
2. **AND / OR / XOR:** Bitwise logical operations.
3. **SLL:** Shift Left Logical ($A \ll B[4:0]$, filling low bits with zeros).
4. **SRL:** Shift Right Logical ($A \gg B[4:0]$, filling high bits with zeros).
5. **SRA:** Shift Right Arithmetic ($A \gg B[4:0]$, replicating sign bit $A[31]$).
6. **SLT (Set Less Than - Signed):** Result is $1$ if $A < B$ (signed comparison), else $0$.
7. **SLTU (Set Less Than - Unsigned):** Result is $1$ if $A < B$ (unsigned comparison), else $0$.

---

## 14. Register File Architecture

The Register File is an array of $32 \times 32$-bit registers designed with:
- **Two Independent Asynchronous Read Ports:**
  - `rs1_addr[4:0]` drives `rs1_data[31:0]` combinational output.
  - `rs2_addr[4:0]` drives `rs2_data[31:0]` combinational output.
  - Asynchronous means: read data is valid immediately after address settles (no clock edge needed).
- **One Synchronous Write Port:**
  - `rd_addr[4:0]`, `rd_data[31:0]`, `reg_write_en`.
  - Writes occur strictly on the **rising clock edge** when `reg_write_en = 1`.

```
                  +-----------------------------------+
rs1_addr [4:0] -->| Read Port 1 (Asynch)              |--> rs1_data [31:0]
rs2_addr [4:0] -->| Read Port 2 (Asynch)              |--> rs2_data [31:0]
                  |                                   |
rd_addr [4:0]  -->| Write Port (Synch @ PosEdge)      |
rd_data [31:0] -->|                                   |
reg_write_en   -->|  [x0 = 0, x1, x2, ..., x31]       |
clk            -->|                                   |
                  +-----------------------------------+
```

### Hardwiring `x0` to Zero:
In synthesizable SystemVerilog, `x0` is enforced either by:
1. Masking writes: Never writing to index 0:
   ```systemverilog
   if (reg_write_en && (rd_addr != 5'd0))
       registers[rd_addr] <= rd_data;
   ```
2. Forcing read bypass:
   ```systemverilog
   assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 : registers[rs1_addr];
   ```
*Best Practice:* Implement **both** to guarantee that `x0` never diverges under any synthesis mapping.

---

## 15. The 5 Instruction Types of RV32I

RISC-V instructions are 32 bits wide, aligned on 4-byte boundaries. Every instruction belongs to one of six fundamental formats:

```
        31        25 24        20 19        15 14   12 11        7 6            0
R-Type: |  funct7   |    rs2     |    rs1     |funct3|    rd      |    opcode    |
I-Type: |        imm[11:0]       |    rs1     |funct3|    rd      |    opcode    |
S-Type: | imm[11:5] |    rs2     |    rs1     |funct3|  imm[4:0]  |    opcode    |
B-Type: |imm[12|10:5]    rs2     |    rs1     |funct3|imm[4:1|11] |    opcode    |
U-Type: |                 imm[31:12]                 |    rd      |    opcode    |
J-Type: |imm[20|10:1|11|19:12]                       |    rd      |    opcode    |
```

### Purpose of Each Format:
- **R-type (Register):** Pure register-to-register arithmetic (`ADD`, `SUB`, `AND`, `OR`, `SLT`).
- **I-type (Immediate):** Immediate arithmetic (`ADDI`, `ANDI`), loads (`LW`, `LB`), and jump-and-link register (`JALR`).
- **S-type (Store):** Storing registers to memory (`SW`, `SH`, `SB`). Note: S-type splits the immediate across bits `[31:25]` and `[11:7]` so that `rs1` and `rs2` remain at the **exact same bit positions** as R-type!
- **B-type (Branch):** Conditional branches (`BEQ`, `BNE`, `BLT`, `BGE`). Uses a scrambled immediate representing a multiple of 2 bytes ($PC$-relative jump).
- **U-type (Upper Immediate):** 20-bit upper immediates for loading large constants (`LUI`) or $PC$-relative address calculation (`AUIPC`).
- **J-type (Jump):** Unconditional jump and link (`JAL`).

> [!TIP]
> **Why are RISC-V immediate bitfields scrambled?**
> Notice that `opcode` is always at bits `[6:0]`, `rd` is always at `[11:7]`, `rs1` is always at `[19:15]`, and `rs2` is always at `[24:20]`.
> The decoder **never has to multiplex register address lines**. It decodes register source addresses in parallel before it even knows what the instruction is! This saves silicon area and critical-path latency.

---

## 16. Datapath versus Control Path

A processor is cleanly bifurcated into two subsystems:

```
+========================================================================+
|                              CONTROL PATH                              |
|       Decodes Opcode, funct3, funct7 -> Drives Control Lines:          |
|    ALUSrc, ALUOp, RegWrite, MemRead, MemWrite, Branch, Jump, MemToReg  |
+========================================================================+
                                   |
                  (Control Wires: Enable, Select, Mode)
                                   v
+========================================================================+
|                               DATAPATH                                 |
|  Physical components that hold, route, and transform 32-bit data words:|
|       PC ---> InstMem ---> RegFile ---> ALU ---> DataMem ---> MUX      |
+========================================================================+
```

- **Datapath:** The "muscles." The operational buses, multiplexers, ALU, PC, and registers through which 32-bit data flows.
- **Control Path:** The "brain." Combinational logic that reads instruction bitfields and activates the multiplexers and write-enable wires in the datapath.

---

## 17. Single-Cycle versus Pipelined Architecture

### 17.1 Single-Cycle Processor
In a single-cycle implementation, **one instruction executes completely in exactly one clock cycle**.
- Clock period $T_{\text{clk}}$ must be long enough to accommodate the **sum of all five stages** in the slowest instruction (`LW`):
$$T_{\text{clk}} = t_{\text{IF}} + t_{\text{ID}} + t_{\text{EX}} + t_{\text{MEM}} + t_{\text{WB}}$$
- If each stage takes $2\text{ ns}$, $T_{\text{clk}} = 10\text{ ns} \implies F_{\max} = 100\text{ MHz}$.
- **Instructions Per Cycle (IPC):** Exactly $1.0$.

### 17.2 Pipelined Processor
Pipelining breaks the single long datapath into five discrete stages separated by **Pipeline Registers** (IF/ID, ID/EX, EX/MEM, MEM/WB).
- Instead of waiting for one instruction to complete all five stages, **five different instructions are in flight simultaneously**.
- Clock period is determined by the **slowest single stage**:
$$T_{\text{clk}} = \max(t_{\text{IF}}, t_{\text{ID}}, t_{\text{EX}}, t_{\text{MEM}}, t_{\text{WB}}) + t_{\text{pipeline\_reg}}$$
- With $2\text{ ns}$ per stage: $T_{\text{clk}} \approx 2\text{ ns} \implies F_{\max} \approx 500\text{ MHz}$ (a $5\times$ throughput increase!).

```
Clock Cycle:      1      2      3      4      5      6      7
Instruction 1:  [IF]   [ID]   [EX]   [MEM]  [WB]
Instruction 2:         [IF]   [ID]   [EX]   [MEM]  [WB]
Instruction 3:                [IF]   [ID]   [EX]   [MEM]  [WB]
Instruction 4:                       [IF]   [ID]   [EX]   [MEM]  [WB]
Instruction 5:                              [IF]   [ID]   [EX]   [MEM]
```

### Latency versus Throughput:
- **Latency:** Time taken for an individual instruction to complete. (Pipelining slightly *increases* individual latency due to pipeline register overhead).
- **Throughput:** Number of instructions completed per second. (Pipelining dramatically *multiplies* throughput).

---

## Assessment: Module 0 Engineering Competency

To establish mastery before opening code files, work through the following engineering problems.

### Part A: Conceptual & Architectural Analysis
1. Why does RISC-V split the immediate fields of the S-type and B-type instructions across non-contiguous bit positions instead of placing them in one clean 12-bit block?
2. If an instruction attempts to execute `addi x0, x1, 10`, explain what happens to the result in both the datapath and the register file.
3. Why is an asynchronous reset assertion with synchronous de-assertion preferred in industrial RTL over a pure asynchronous reset?

### Part B: Binary Arithmetic & Two's Complement
4. Convert `-42` (decimal) into an 8-bit Two's Complement binary number and express it in Hexadecimal.
5. Perform 8-bit Two's complement addition: `0x7E` + `0x0F`. 
   - What is the hexadecimal sum?
   - Does this operation produce an unsigned carry out?
   - Does this operation produce a signed overflow? Explain using the sign bits.
6. Take the 12-bit signed immediate `0xFE4`. Sign-extend it to 32 bits and give the result in hexadecimal.

### Part C: Digital Timing & Maximum Frequency ($F_{\max}$)
7. A single-cycle RISC-V processor has the following stage delays:
   - Instruction Fetch (IMEM): $2.2\text{ ns}$
   - Instruction Decode & Register Read: $1.1\text{ ns}$
   - ALU Execution: $2.5\text{ ns}$
   - Data Memory Access (DMEM): $2.8\text{ ns}$
   - Register File Writeback Setup: $0.4\text{ ns}$
   - Program Counter Register $t_{\text{cq}}$: $0.3\text{ ns}$
   - Multiplexer delays: $0.2\text{ ns}$ each (two MUXes along the critical path).
   
   **Questions:**
   - What is the critical path of the single-cycle processor, and which instruction exercises it?
   - Calculate the minimum clock period $T_{\text{clk}}$ and maximum operating frequency $F_{\max}$.
   - If this processor is converted into an ideal 5-stage balanced pipeline where each stage takes $2.8\text{ ns}$ and each pipeline register has $t_{\text{cq}} = 0.2\text{ ns}$ and $t_{\text{setup}} = 0.2\text{ ns}$, what is the new $F_{\max}$? What is the theoretical speedup?

### Part D: Instruction Decoding
8. Given the 32-bit machine code word `0x00510113`:
   - Split it into binary fields: `[31:25]`, `[24:20]`, `[19:15]`, `[14:12]`, `[11:7]`, `[6:0]`.
   - Identify the opcode, funct3, rd, rs1, and immediate.
   - What is the assembly instruction?
