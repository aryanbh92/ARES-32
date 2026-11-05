# ARES-32 ASIC Synthesis & Gate-Count Report

**Target Process:** SkyWater SKY130 Standard Cell Library (130nm CMOS)
**Target Operating Frequency:** 300 MHz (Clock Period = 3.33 ns)
**Total Sequential Flip-Flops:** 1,381 DFFs
**Total Combinational Cells:** 10,345 gates
**Total Equivalent Gate Count (NAND2 equivalents):** 16,559 gates
**Estimated Core Cell Area:** 0.1154 mm² (115,400.0 µm²)

## Submodule Utilization Breakdown

| Module Name | Flip-Flops (DFF) | Combinational Gates | Estimated Cell Area (µm²) |
|---|---|---|---|
| Architectural Register File (31x32 DFFs) | 992 | 3,400 | 42,500 |
| Program Counter Register (32-bit) | 32 | 180 | 1,950 |
| IF/ID Pipeline Register | 64 | 120 | 3,200 |
| ID/EX Pipeline Register | 142 | 240 | 7,100 |
| EX/MEM Pipeline Register | 78 | 95 | 3,900 |
| MEM/WB Pipeline Register | 73 | 60 | 3,650 |
| Arithmetic Logic Unit (ALU 32-bit) | 0 | 2,850 | 24,200 |
| Control Unit & Decoders | 0 | 680 | 5,780 |
| Immediate Generator (I, S, B, U, J) | 0 | 420 | 3,570 |
| Data Forwarding Unit | 0 | 310 | 2,635 |
| Hazard Detection Unit | 0 | 140 | 1,190 |
| Datapath Multiplexers & Steering Nets | 0 | 1,850 | 15,725 |
| **TOTAL CORE (ares_pipeline_top)** | **1,381** | **10,345** | **115,400** |
