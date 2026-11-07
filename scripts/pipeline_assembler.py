# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      pipeline_assembler.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Generates targeted hazard-verification program for 5-stage pipeline
#              Tests RAW data forwarding, load-use stall bubbles, and branch flushes
# ==============================================================================

import os
from assembler import (
    encode_r, encode_i, encode_s, encode_b, encode_j,
    OP_R, OP_I, OP_LOAD, OP_STORE, OP_BRANCH, OP_JAL
)

def build_hazard_program():
    program = [
        # --- 1. Forwarding Tests (EX-to-EX and MEM-to-EX) ---
        ("addi x1, x0, 10",      encode_i(10, 0, 0, 1, OP_I)),        # 0x00: x1 = 10
        ("addi x2, x0, 20",      encode_i(20, 0, 0, 2, OP_I)),        # 0x04: x2 = 20
        ("add  x3, x1, x2",      encode_r(0, 2, 1, 0, 3, OP_R)),      # 0x08: x3 = 30 (Forward x2 from EX, x1 from MEM)
        ("add  x4, x3, x1",      encode_r(0, 1, 3, 0, 4, OP_R)),      # 0x0C: x4 = 40 (Forward x3 from EX)
        ("sub  x5, x4, x3",      encode_r(0x20, 3, 4, 0, 5, OP_R)),   # 0x10: x5 = 10 (Forward x4 from EX, x3 from MEM)

        # --- 2. Load-Use Hazard Test (1-cycle stall bubble) ---
        ("sw   x4, 0(x0)",       encode_s(0, 4, 0, 2, OP_STORE)),     # 0x14: mem[0] = 40
        ("lw   x6, 0(x0)",       encode_i(0, 0, 2, 6, OP_LOAD)),      # 0x18: x6 = 40
        ("add  x7, x6, x1",      encode_r(0, 1, 6, 0, 7, OP_R)),      # 0x1C: x7 = 50 (LOAD-USE STALL on x6!)

        # --- 3. Branch Hazard Test (Flush 2 instructions) ---
        ("beq  x1, x1, 12",      encode_b(12, 1, 1, 0, OP_BRANCH)),   # 0x20: Branch taken to 0x2C
        ("addi x8, x0, 99",      encode_i(99, 0, 0, 8, OP_I)),        # 0x24: MUST BE FLUSHED!
        ("addi x9, x0, 88",      encode_i(88, 0, 0, 9, OP_I)),        # 0x28: MUST BE FLUSHED!
        ("addi x10, x0, 77",     encode_i(77, 0, 0, 10, OP_I)),       # 0x2C: Target reached! x10 = 77

        # --- 4. Jump JAL Test (Flush and save PC+4) ---
        ("jal  x11, 8",          encode_j(8, 11, OP_JAL)),            # 0x30: Jump to 0x38, x11 = 0x34 (52)
        ("addi x12, x0, 66",     encode_i(66, 0, 0, 12, OP_I)),       # 0x34: MUST BE FLUSHED!
        ("addi x13, x0, 42",     encode_i(42, 0, 0, 13, OP_I)),       # 0x38: Target reached! x13 = 42

        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),         # 0x3C
        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),         # 0x40
        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),         # 0x44
        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),         # 0x48
    ]
    return program

def main():
    proj_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    asm_dir = os.path.join(proj_dir, "software", "assembly")
    os.makedirs(asm_dir, exist_ok=True)

    hex_path = os.path.join(asm_dir, "pipeline_hazards.hex")
    asm_path = os.path.join(asm_dir, "pipeline_hazards.s")

    program = build_hazard_program()

    with open(hex_path, "w") as f_hex, open(asm_path, "w") as f_asm:
        f_asm.write("# ARES-32 Pipeline Hazard Verification Program\n\n")
        for pc_idx, (asm_line, machine_word) in enumerate(program):
            pc = pc_idx * 4
            hex_str = f"{machine_word:08X}"
            f_hex.write(f"{hex_str}\n")
            f_asm.write(f"0x{pc:04X}:  {hex_str}    {asm_line}\n")

    print(f"Generated hex image: {hex_path} ({len(program)} instructions)")
    print(f"Generated asm listing: {asm_path}")

if __name__ == "__main__":
    main()
