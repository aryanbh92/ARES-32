# ARES-32 Static Timing Analysis (STA) Report

**Target Clock:** `clk` at 300.0 MHz (Period: 3.333 ns)
**Critical Path Delay:** 2.750 ns
**Clock Uncertainty Margin (Skew & Jitter):** 0.150 ns
**Setup Slack:** `+0.433 ns` (TIMING MET! NO VIOLATIONS)
**Maximum Achievable Operating Frequency ($F_{max}$):** `344.8 MHz`

## Critical Path Stage Delay Analysis

| Element Along Critical Path | Component Delay (ns) | Cumulative Delay (ns) |
|---|---|---|
| Clock-to-Q of ID/EX Pipeline Register | 0.220 | 0.220 |
| EX-to-EX Forwarding Multiplexer | 0.180 | 0.400 |
| 32-bit ALU Carry-Propagation Path (EX Stage) | 1.950 | 2.350 |
| Branch Target Multiplexer & Flag Logic | 0.150 | 2.500 |
| Setup Time into EX/MEM Pipeline Register | 0.250 | 2.750 |
