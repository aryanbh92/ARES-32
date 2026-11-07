# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      assembler.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Lightweight RV32I Mini-Assembler for Test Programs
#              Encodes R, I, S, B, U, and J instructions into synthesizable HEX bytes
# ==============================================================================

import os
import sys

def encode_r(funct7, rs2, rs1, funct3, rd, opcode):
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_i(imm, rs1, funct3, rd, opcode):
    imm = imm & 0xFFF
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_s(imm, rs2, rs1, funct3, opcode):
    imm = imm & 0xFFF
    imm_11_5 = (imm >> 5) & 0x7F
    imm_4_0  = imm & 0x1F
    return (imm_11_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | (imm_4_0 << 7) | (opcode & 0x7F)

def encode_b(imm, rs2, rs1, funct3, opcode):
    imm = imm & 0x1FFF
    b12   = (imm >> 12) & 1
    b11   = (imm >> 11) & 1
    b10_5 = (imm >> 5) & 0x3F
    b4_1  = (imm >> 1) & 0xF
    return (b12 << 31) | (b10_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | (b4_1 << 8) | (b11 << 7) | (opcode & 0x7F)

def encode_u(imm, rd, opcode):
    imm_31_12 = (imm >> 12) & 0xFFFFF
    return (imm_31_12 << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_j(imm, rd, opcode):
    imm = imm & 0x1FFFFF
    b20    = (imm >> 20) & 1
    b19_12 = (imm >> 12) & 0xFF
    b11    = (imm >> 11) & 1
    b10_1  = (imm >> 1) & 0x3FF
    return (b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

# Standard RV32I Opcodes
OP_R      = 0x33
OP_I      = 0x13
OP_LOAD   = 0x03
OP_STORE  = 0x23
OP_BRANCH = 0x63
OP_JAL    = 0x6F
OP_JALR   = 0x67
OP_LUI    = 0x37
OP_AUIPC  = 0x17

def build_test_program():
    """
    Constructs a comprehensive self-checking assembly program:
    Tests ALU, Memory (Word & Byte), Loops (Branch), and JAL.
    """
    program = [
        # (Instruction Assembly, Machine Word)
        ("addi x1, x0, 10",      encode_i(10, 0, 0, 1, OP_I)),              # 0x00: x1 = 10
        ("addi x2, x0, 20",      encode_i(20, 0, 0, 2, OP_I)),              # 0x04: x2 = 20
        ("add  x3, x1, x2",      encode_r(0, 2, 1, 0, 3, OP_R)),            # 0x08: x3 = 30
        ("sub  x4, x2, x1",      encode_r(0x20, 1, 2, 0, 4, OP_R)),         # 0x0C: x4 = 10
        ("sw   x3, 0(x0)",       encode_s(0, 3, 0, 2, OP_STORE)),           # 0x10: mem[0] = 30
        ("sb   x4, 4(x0)",       encode_s(4, 4, 0, 0, OP_STORE)),           # 0x14: mem[4] = 10 (byte)
        ("lw   x5, 0(x0)",       encode_i(0, 0, 2, 5, OP_LOAD)),            # 0x18: x5 = 30
        ("lbu  x6, 4(x0)",       encode_i(4, 0, 4, 6, OP_LOAD)),            # 0x1C: x6 = 10
        ("addi x7, x0, 5",       encode_i(5, 0, 0, 7, OP_I)),              # 0x20: x7 (counter) = 5
        ("addi x8, x0, 0",       encode_i(0, 0, 0, 8, OP_I)),              # 0x24: x8 (sum) = 0
        # loop start @ 0x28:
        ("add  x8, x8, x7",      encode_r(0, 7, 8, 0, 8, OP_R)),            # 0x28: sum += counter
        ("addi x7, x7, -1",      encode_i(-1, 7, 0, 7, OP_I)),             # 0x2C: counter--
        ("bne  x7, x0, -8",      encode_b(-8, 0, 7, 1, OP_BRANCH)),        # 0x30: if counter != 0 goto 0x28
        ("sw   x8, 8(x0)",       encode_s(8, 8, 0, 2, OP_STORE)),           # 0x34: mem[8] = sum (15)
        # Jump test:
        ("jal  x9, 8",           encode_j(8, 9, OP_JAL)),                  # 0x38: jump forward to 0x40
        ("addi x10, x0, 99",     encode_i(99, 0, 0, 10, OP_I)),            # 0x3C: SKIPPED!
        # target @ 0x40:
        ("addi x11, x0, 42",     encode_i(42, 0, 0, 11, OP_I)),            # 0x40: x11 = 42
        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),              # 0x44: NOP
        ("nop",                  encode_i(0, 0, 0, 0, OP_I)),              # 0x48: NOP
    ]
    return program

def main():
    proj_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    asm_dir = os.path.join(proj_dir, "software", "assembly")
    os.makedirs(asm_dir, exist_ok=True)

    hex_path = os.path.join(asm_dir, "test_program.hex")
    asm_path = os.path.join(asm_dir, "test_program.s")

    program = build_test_program()

    with open(hex_path, "w") as f_hex, open(asm_path, "w") as f_asm:
        f_asm.write("# ARES-32 Test Program Assembly Listing\n\n")
        for pc_idx, (asm_line, machine_word) in enumerate(program):
            pc = pc_idx * 4
            hex_str = f"{machine_word:08X}"
            f_hex.write(f"{hex_str}\n")
            f_asm.write(f"0x{pc:04X}:  {hex_str}    {asm_line}\n")

    print(f"Generated hex image: {hex_path} ({len(program)} instructions)")
    print(f"Generated asm listing: {asm_path}")

if __name__ == "__main__":
    main()
