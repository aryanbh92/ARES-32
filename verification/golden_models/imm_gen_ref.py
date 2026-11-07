# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      imm_gen_ref.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Bit-Accurate Golden Reference Model for Immediate Generator
#              Extracts and sign-extends RV32I I, S, B, U, and J immediate formats
# ==============================================================================

import sys

XLEN = 32
MASK32 = 0xFFFFFFFF

class ImmSrc:
    IMM_I = 0
    IMM_S = 1
    IMM_B = 2
    IMM_U = 3
    IMM_J = 4

def sign_extend(val: int, bits: int) -> int:
    sign_bit = 1 << (bits - 1)
    if val & sign_bit:
        return (val - (1 << bits)) & MASK32
    return val & MASK32

def imm_gen_model(inst: int, imm_src: int) -> int:
    inst = inst & MASK32
    b31 = (inst >> 31) & 1

    if imm_src == ImmSrc.IMM_I:
        # inst[31:20] -> 12 bits
        val = (inst >> 20) & 0xFFF
        return sign_extend(val, 12)

    elif imm_src == ImmSrc.IMM_S:
        # inst[31:25] | inst[11:7] -> 7 + 5 = 12 bits
        val = (((inst >> 25) & 0x7F) << 5) | ((inst >> 7) & 0x1F)
        return sign_extend(val, 12)

    elif imm_src == ImmSrc.IMM_B:
        # inst[31] -> 12, inst[7] -> 11, inst[30:25] -> 10:5, inst[11:8] -> 4:1, 0 -> 0
        b12 = (inst >> 31) & 1
        b11 = (inst >> 7) & 1
        b10_5 = (inst >> 25) & 0x3F
        b4_1 = (inst >> 8) & 0x0F
        val = (b12 << 12) | (b11 << 11) | (b10_5 << 5) | (b4_1 << 1)
        return sign_extend(val, 13)

    elif imm_src == ImmSrc.IMM_U:
        # inst[31:12] << 12
        return (inst & 0xFFFFF000) & MASK32

    elif imm_src == ImmSrc.IMM_J:
        # inst[31] -> 20, inst[19:12] -> 19:12, inst[20] -> 11, inst[30:21] -> 10:1, 0 -> 0
        b20 = (inst >> 31) & 1
        b19_12 = (inst >> 12) & 0xFF
        b11 = (inst >> 20) & 1
        b10_1 = (inst >> 21) & 0x3FF
        val = (b20 << 20) | (b19_12 << 12) | (b11 << 11) | (b10_1 << 1)
        return sign_extend(val, 21)

    return 0

def run_tests():
    print("=" * 70)
    print("  ARES-32: Executing Python Golden Immediate Generator Suite")
    print("=" * 70)

    test_vectors = [
        ("I-Type: Positive Immediate (+5)", 0x00510113, ImmSrc.IMM_I, 0x00000005),
        ("I-Type: Negative Sign-Ext (-5)",  0xFFB10113, ImmSrc.IMM_I, 0xFFFFFFFB),
        ("S-Type: Store Positive Offset (+8)", 0x00312423, ImmSrc.IMM_S, 0x00000008),
        ("S-Type: Store Negative Offset (-4)", 0xFE312E23, ImmSrc.IMM_S, 0xFFFFFFFC),
        ("B-Type: Branch Forward (+16)",    0x00310863, ImmSrc.IMM_B, 0x00000010),
        ("B-Type: Branch Backward (-4)",   0xFE000EE3, ImmSrc.IMM_B, 0xFFFFFFFC),
        ("U-Type: Upper Immediate (LUI)",   0x123450B7, ImmSrc.IMM_U, 0x12345000),
        ("J-Type: Jump Forward (+16)",      0x010000EF, ImmSrc.IMM_J, 0x00000010),
        ("J-Type: Jump Backward (-4)",     0xFFDFF0EF, ImmSrc.IMM_J, 0xFFFFFFFC),
    ]

    passed = 0
    failed = 0

    for i, (name, inst, imm_src, expected) in enumerate(test_vectors, 1):
        actual = imm_gen_model(inst, imm_src)
        if actual == expected:
            print(f"[PASS] Test {i:02d}: {name:<35} | Imm: 0x{actual:08X}")
            passed += 1
        else:
            print(f"[FAIL] Test {i:02d}: {name:<35}")
            print(f"       Expected: 0x{expected:08X}, Actual: 0x{actual:08X}")
            failed += 1

    print("=" * 70)
    print(f"Summary: {passed} PASSED, {failed} FAILED")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_tests()
    sys.exit(0 if success else 1)
