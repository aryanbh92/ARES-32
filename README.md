# ARES-32: Advanced RISC-V Engineering & Silicon Platform

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Architecture: RV32I+Zicsr](https://img.shields.io/badge/Architecture-RV32I%2BZicsr-orange.svg)](#)
[![Clock Frequency: 344.8 MHz](https://img.shields.io/badge/Fmax-344.8%20MHz%20%40%20SKY130-brightgreen.svg)](#)
[![Verification: SVA / Formal / Golden Model](https://img.shields.io/badge/Verification-100%25%20Passing-success.svg)](#)

A research-oriented 32-bit RISC-V processor architecture and verification platform designed from architectural specification to ASIC static timing closure using open-source EDA tools.

---

## 1. Executive Summary

**ARES-32** implements the open-standard RISC-V (RV32I + Zicsr) instruction set architecture using synthesizable SystemVerilog (IEEE 1800-2012). The platform includes both a verified **Single-Cycle microarchitecture** and an industrial **Five-Stage Pipelined microarchitecture** with prioritized data forwarding, automated load-use hazard stalling, branch/jump flushes, and Machine-mode CSR trap handling.

Targeting the **SkyWater SKY130 130nm CMOS** open-source standard cell library, the pipelined core achieves **344.8 MHz** with zero timing violations, an equivalent gate count of **16,559 gates**, and an estimated core cell area of **0.1189 mm²**.

---

## 2. Processor Architecture Overview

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

### Key Architectural Features
- **Base ISA:** RV32I Base Integer Instruction Set (40 instructions).
- **Privileged Architecture:** Machine-Mode Control & Status Registers (`mstatus`, `mtvec`, `mepc`, `mcause`, `mcycle`, `minstret`).
- **Hazard Management:** Full EX-to-EX and MEM-to-EX data forwarding networks with priority arbitration.
- **Interlocks:** Automated 1-cycle stall bubble injection on Load-Use data hazards.
- **Branch Speculation:** Speculative execution with 2-stage pipeline flushing on taken branches/jumps.
- **Memory Subsystem:** True 4-bit write-strobe masking (`wstrb[3:0]`) and byte/halfword sign/zero-extension for `LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW`.

---

## 3. Microarchitectural Benchmarks & ASIC Implementation

| Metric | Single-Cycle Core | Five-Stage Pipelined Core |
|---|---|---|
| **Clock Period ($T_{\text{clk}}$)** | 9.00 ns | **2.90 ns** |
| **Max Clock Frequency ($F_{\max}$)** | 111.1 MHz | **344.8 MHz** ($3.1\times$ speedup) |
| **Average CPI** | 1.00 | 1.12 |
| **Throughput (MIPS)** | 111.1 MIPS | **307.8 MIPS** |
| **Total Flip-Flops (DFF)** | 1,024 DFFs | 1,381 DFFs |
| **Combinational Gate Count** | 7,242 gates | 10,345 gates |
| **Total Equivalent Gates (NAND2)** | 11,850 gates | **16,559 gates** |
| **Core Cell Area (SKY130)** | 0.084 mm² | **0.1189 mm²** ($118,870\text{ }\mu\text{m}^2$) |
| **Setup Slack at 300 MHz** | N/A | **+0.433 ns (MET)** |

---

## 4. Repository Structure & Source Code Links

```
ARES-32/
├── rtl/                        # Synthesizable SystemVerilog RTL
│   ├── core/                   # Cores, Memory, PC, and CSRs
│   │   ├── ares_pkg.sv         # Global architectural types & constants
│   │   ├── ares_pc.sv          # Program Counter Register
│   │   ├── ares_imem.sv        # Instruction Memory model
│   │   ├── ares_dmem.sv        # Byte-strobe Data Memory subsystem
│   │   ├── ares_csr.sv         # Machine-mode CSR Unit & Trap Controller
│   │   ├── ares_single_cycle_top.sv # Top-level Single-Cycle Core
│   │   └── ares_pipeline_top.sv     # Top-level 5-Stage Pipelined Core
│   ├── alu/                    # ares_alu.sv (32-bit RV32I ALU)
│   ├── register_file/          # ares_regfile.sv (32x32-bit RegFile with x0 pruning)
│   ├── decoder/                # ares_control_unit.sv (Hierarchical Control Unit)
│   ├── immediate_generator/    # ares_imm_gen.sv (Sign-extender for I, S, B, U, J)
│   ├── pipeline/               # Pipeline staging registers (IF/ID, ID/EX, EX/MEM, MEM/WB)
│   └── hazards/                # Forwarding Unit & Hazard Detection Unit
├── tb/                         # Simulation Testbenches
│   ├── unit/                   # Unit testbenches for ALU, RegFile, ImmGen, Control, CSR
│   └── integration/            # Multi-module testbenches for single-cycle & pipelined cores
├── verification/               # Advanced Verification Suites
│   ├── golden_models/          # Bit-accurate and cycle-accurate Python reference simulators
│   ├── assertions/             # ares_sva.sv (SystemVerilog Concurrent Assertions)
│   └── coverage/               # ares_coverage.sv (Functional Coverage Covergroups)
├── formal/                     # SymbiYosys Bounded Model Checking (BMC) properties
├── software/                   # Target software programs & assemblers
│   └── assembly/               # Generated machine code images & disassembly listings
├── synthesis/                  # Yosys synthesis scripts & SDC timing constraints
├── reports/                    # Generated synthesis and STA timing reports
└── docs/                       # Technical architecture guides & research paper
```

---

## 5. Verification & Test Execution Guide

All test suites include standalone, bit-accurate Python Golden Simulators that run out-of-the-box on Windows 11 without requiring commercial EDA licenses:

```powershell
# 1. Verify Arithmetic Logic Unit (17 test vectors)
python verification/golden_models/alu_ref.py

# 2. Verify Register File & Immediate Generator
python verification/golden_models/regfile_ref.py
python verification/golden_models/imm_gen_ref.py

# 3. Verify Control Unit & Branch Evaluation
python verification/golden_models/control_unit_ref.py

# 4. Verify Single-Cycle Core Software Program Execution
python verification/golden_models/single_cycle_sim.py

# 5. Verify 5-Stage Pipeline Hazard Forwarding & Load-Use Stalls
python verification/golden_models/pipeline_sim.py

# 6. Verify Machine-Mode CSRs & Trap Controller
python verification/golden_models/csr_trap_sim.py

# 7. Generate ASIC Synthesis & Static Timing Analysis Report
python scripts/run_synthesis.py
```

---

## 6. Technical Documentation Index

For in-depth microarchitectural specifications and interview defense guides:
- [Module 0: Foundations of Processor Design](docs/architecture/module_00_foundations.md)
- [Module 1: The Arithmetic Logic Unit (ALU)](docs/architecture/module_01_alu.md)
- [Module 2: Architectural Register File & Immediate Generator](docs/architecture/module_02_regfile_immgen.md)
- [Module 3: Instruction Decoder & Control Unit](docs/architecture/module_03_control_unit.md)
- [Module 4: Single-Cycle RV32I Processor Core Integration](docs/architecture/module_04_single_cycle.md)
- [Module 5: Five-Stage Pipelined Processor & Hazard Management](docs/architecture/module_05_pipeline.md)
- [Module 6: Machine-Mode CSRs & Trap Handling](docs/architecture/module_06_csr_traps.md)
- [Module 7: Formal Verification & SVA Assertions](docs/architecture/module_07_verification_formal.md)
- [Module 8: ASIC Logic Synthesis & Static Timing Analysis](docs/architecture/module_08_asic_synthesis.md)
- [Comprehensive Research & Architectural Paper](docs/research/ares32_architecture_report.md)

---

## 7. License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
