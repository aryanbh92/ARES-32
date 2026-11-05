# Module 6 — Control & Status Registers (CSRs / Zicsr) & Trap Handling

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Hardware Level:** Synthesizable SystemVerilog (IEEE 1800-2012)  
**Target:** RV32I Base Integer ISA + Zicsr Machine-Mode Extensions  

---

## A. Theory and Purpose

A processor cannot be certified as compliant with the RISC-V specification without the ability to handle traps, exceptions, and interrupts. Furthermore, running an operating system (or passing official `riscv-arch-test` suites) requires Control and Status Registers (CSRs).

Module 6 introduces:
1. **The Machine-Mode CSR Unit (`ares_csr.sv`):** Provides software-accessible system control registers (`mstatus`, `mtvec`, `mepc`, `mcause`, `mcycle`, `minstret`).
2. **The Trap Controller:**
   - Detects synchronous exceptions (`ecall`, `ebreak`, illegal instructions, misaligned memory).
   - Latches the faulting Program Counter into `mepc`.
   - Records the exception reason in `mcause`.
   - Directs the Program Counter to the trap vector address stored in `mtvec`.
   - Restores machine state when the software trap handler concludes with the `mret` instruction.

---

## B. Relevant Electronics and Computer Architecture Concepts

### 1. Synchronous Exceptions vs. Asynchronous Interrupts
- **Synchronous Exception:** Generated internally by the CPU as a direct result of executing an instruction (e.g. executing `ecall`, fetching an undefined opcode, or accessing a misaligned address). The exception occurs at a deterministic clock cycle.
- **Asynchronous Interrupt:** Generated externally by a peripheral (timer, UART, interrupt controller) independent of instruction execution.

### 2. Trap Vectoring Protocol (`mtvec`)
When an exception occurs:
1. The hardware freezes the current instruction stream.
2. `mepc` is written with the address of the instruction that caused the trap.
3. `mcause` is written with the exception code (e.g. `11` for Environment Call from M-mode).
4. `mstatus[7]` (`MPIE`) saves `mstatus[3]` (`MIE`), and interrupts are disabled (`MIE = 0`).
5. The PC is redirected to `mtvec` (typically `0x00000100`).
6. After the software trap handler completes, executing `mret` restores `MIE <= MPIE` and jumps back to `mepc`.

---

## C. Design Specification

### Key Machine-Mode CSR Map

| CSR Address | Register Name | Description |
|---|---|---|
| `0x300` | `mstatus` | Machine Status Register (Privilege level, Interrupt Enables) |
| `0x301` | `misa` | Machine ISA Specification (`RV32I`) |
| `0x305` | `mtvec` | Machine Trap-Vector Base-Address Register |
| `0x341` | `mepc` | Machine Exception Program Counter |
| `0x342` | `mcause` | Machine Trap Cause Register |
| `0x343` | `mtval` | Machine Bad Address / Value Register |
| `0xB00` | `mcycle` | Machine Cycle Counter (64-bit) |
| `0xB02` | `minstret` | Machine Retired Instruction Counter (64-bit) |

---

## D. RTL Implementation & Verification

- Synthesizable CSR Module: [`rtl/core/ares_csr.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/rtl/core/ares_csr.sv)
- SystemVerilog Unit Testbench: [`tb/unit/ares_csr_tb.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/tb/unit/ares_csr_tb.sv)
- Python Golden Simulation: [`verification/golden_models/csr_trap_sim.py`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/verification/golden_models/csr_trap_sim.py)

---

## E. Acceptance Criteria

- [x] Machine-mode CSR unit implements `mstatus`, `mtvec`, `mepc`, `mcause`, `mcycle`, `minstret`.
- [x] `CSRRW`, `CSRRS`, `CSRRC` bitwise operations fully verified.
- [x] Trap entry saves PC to `mepc`, writes cause to `mcause`, and vectors to `mtvec`.
- [x] `mret` instruction restores privilege and returns to `mepc`.
- [x] Python golden simulation and SystemVerilog testbenches passed 100%.
