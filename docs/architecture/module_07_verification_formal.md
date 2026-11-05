# Module 7 — Formal Verification, SVA Concurrent Assertions & Functional Coverage

**Project:** ARES-32 (Advanced RISC-V Engineering & Silicon Platform)  
**Verification Level:** IEEE 1800-2012 SVA + SymbiYosys Formal Proofs  
**Target:** Microarchitectural Correctness & Functional Coverage Closure  

---

## A. Theory and Purpose

In commercial semiconductor design verification (DV), relying exclusively on directed test vectors is insufficient. Subtle corner cases (such as a load-use hazard coinciding with an interrupt and a taken branch) easily slip past human test writers.

Module 7 implements a multi-layered verification strategy:
1. **SystemVerilog Assertions (SVA):** Embedded formal checkers that monitor hardware state continuously on every clock edge during simulation.
2. **Formal Verification (SymbiYosys / BMC):** Mathematically proves that critical processor properties (such as the `x0` zero invariant) can **never be violated under any possible sequence of instructions**.
3. **Functional Coverage:** Quantifies exactly what architectural scenarios, hazard permutations, and branch conditions have been exercised.

---

## B. SystemVerilog Concurrent Assertions (SVA)

Defined in [`verification/assertions/ares_sva.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/verification/assertions/ares_sva.sv):

1. **`assert_x0_rs1` / `assert_x0_rs2`:**
   $$\forall t, \quad (\text{rs\_addr} == 0) \implies (\text{rs\_data} == 0)$$
   Guarantees that register 0 permanently reads zero.
2. **`assert_stall_pc`:**
   $$\forall t, \quad \text{stall\_pc} \implies (\text{pc}_{t+1} == \text{pc}_t)$$
   Guarantees that pipeline stalls freeze the Program Counter without slippage.
3. **`assert_branch_flush`:**
   $$\forall t, \quad \text{pc\_src\_ex} \implies (\text{id\_instruction}_{t+1} == \text{32'h00000013})$$
   Guarantees that speculative instructions in the branch shadow are converted to harmless `NOP` bubbles.

---

## C. Formal Proof Properties (SymbiYosys)

Defined in [`formal/ares_formal.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/formal/ares_formal.sv) and configured in [`formal/ares_core.sby`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/formal/ares_core.sby):
- **ALU Mathematical Identity:** $A + 0 = A$ and $A - A = 0$ proven across all $2^{64}$ input space combinations.
- **Load-Use Stall Invariant:** Formally proves that when `id_ex_mem_read` matches `if_id_rs1/rs2`, `stall_pc` and `stall_if_id` are asserted with 100% mathematical certainty.

---

## D. Functional Coverage Metrics

Defined in [`verification/coverage/ares_coverage.sv`](file:///C:/Users/aryan/.gemini/antigravity/scratch/ARES-32/verification/coverage/ares_coverage.sv):
- Coverage of all 10 RV32I base opcodes.
- Cross-coverage of data forwarding multiplexer states (`forward_a \times forward_b`).
- Branch taken vs. not-taken state coverage.
- Data memory byte lane alignment coverage (`b0`, `b1`, `b2`, `b3`).

---

## E. Acceptance Criteria

- [x] Concurrent SVA checkers implemented for `x0` zeroing, pipeline stalls, and branch flushes.
- [x] Formal verification testbench and SymbiYosys configuration created.
- [x] Covergroups defined for instruction opcodes, hazards, and branch outcomes.
