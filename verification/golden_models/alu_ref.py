# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      alu_ref.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Bit-Accurate Golden Reference Model for the RV32I ALU
#              Simulates 10 arithmetic/logic operations with 32-bit truncation & sign casting
# ==============================================================================

import sys

XLEN = 32
MASK32 = 0xFFFFFFFF
SIGN_BIT = 1 << 31

class AluOp:
    ADD  = 0
    SUB  = 1
    SLL  = 2
    SLT  = 3
    SLTU = 4
    XOR  = 5
    SRL  = 6
    SRA  = 7
    OR   = 8
    AND  = 9

def to_signed(val: int) -> int:
    """Convert 32-bit unsigned integer to signed Two's complement integer."""
    val = val & MASK32
    if val & SIGN_BIT:
        return val - (1 << 32)
    return val

def to_unsigned(val: int) -> int:
    """Clamp integer to 32-bit unsigned representation."""
    return val & MASK32

def alu_reference_model(a: int, b: int, op: int):
    """
    Bit-accurate behavioral model of the ARES-32 ALU.
    Returns: (alu_result: int, zero_flag: int)
    """
    a_u = to_unsigned(a)
    b_u = to_unsigned(b)
    a_s = to_signed(a)
    b_s = to_signed(b)
    shamt = b_u & 0x1F  # lower 5 bits

    if op == AluOp.ADD:
        res = a_u + b_u
    elif op == AluOp.SUB:
        res = a_u - b_u
    elif op == AluOp.AND:
        res = a_u & b_u
    elif op == AluOp.OR:
        res = a_u | b_u
    elif op == AluOp.XOR:
        res = a_u ^ b_u
    elif op == AluOp.SLL:
        res = a_u << shamt
    elif op == AluOp.SRL:
        res = a_u >> shamt
    elif op == AluOp.SRA:
        res = a_s >> shamt
    elif op == AluOp.SLT:
        res = 1 if a_s < b_s else 0
    elif op == AluOp.SLTU:
        res = 1 if a_u < b_u else 0
    else:
        res = 0

    res_32 = to_unsigned(res)
    zero = 1 if res_32 == 0 else 0
    return res_32, zero

def run_tests():
    print("=" * 70)
    print("     ARES-32: Executing Python Golden ALU Verification Suite")
    print("=" * 70)

    test_vectors = [
        # (name, a, b, op, expected_res, expected_zero)
        ("ADD: 25 + 17", 25, 17, AluOp.ADD, 42, 0),
        ("ADD: 0 + 0", 0, 0, AluOp.ADD, 0, 1),
        ("ADD: 100 + (-25)", 100, -25, AluOp.ADD, 75, 0),
        ("SUB: 100 - 40", 100, 40, AluOp.SUB, 60, 0),
        ("SUB: Equal Operands (Zero)", 0xA5A5A5A5, 0xA5A5A5A5, AluOp.SUB, 0, 1),
        ("SUB: 10 - 20 (Negative)", 10, 20, AluOp.SUB, 0xFFFFFFF6, 0),
        ("AND: F0F0AAAA & 0F0F5555", 0xF0F0AAAA, 0x0F0F5555, AluOp.AND, 0, 1),
        ("OR:  F0F0AAAA | 0F0F5555", 0xF0F0AAAA, 0x0F0F5555, AluOp.OR, 0xFFFFFFFF, 0),
        ("XOR: F0F0AAAA ^ 0F0F5555", 0xF0F0AAAA, 0x0F0F5555, AluOp.XOR, 0xFFFFFFFF, 0),
        ("SLL: 1 << 4", 1, 4, AluOp.SLL, 0x10, 0),
        ("SRL: 0x80000000 >> 2", 0x80000000, 2, AluOp.SRL, 0x20000000, 0),
        ("SRA: 0x80000000 >>> 2", 0x80000000, 2, AluOp.SRA, 0xE0000000, 0),
        ("SLL: Masked shamt (36 & 31 = 4)", 1, 36, AluOp.SLL, 0x10, 0),
        ("SLT:  -1 < 1 (Signed True)", 0xFFFFFFFF, 1, AluOp.SLT, 1, 0),
        ("SLTU: 0xFFFFFFFF < 1 (Unsigned False)", 0xFFFFFFFF, 1, AluOp.SLTU, 0, 1),
        ("SLT:  5 < 10 (Signed True)", 5, 10, AluOp.SLT, 1, 0),
        ("SLT:  10 < 10 (Signed False)", 10, 10, AluOp.SLT, 0, 1),
    ]

    passed = 0
    failed = 0

    for i, (name, a, b, op, exp_res, exp_zero) in enumerate(test_vectors, 1):
        actual_res, actual_zero = alu_reference_model(a, b, op)
        if actual_res == exp_res and actual_zero == exp_zero:
            print(f"[PASS] Test {i:02d}: {name:<35} | Res: 0x{actual_res:08X} | Zero: {actual_zero}")
            passed += 1
        else:
            print(f"[FAIL] Test {i:02d}: {name:<35}")
            print(f"       Expected: Res=0x{exp_res:08X}, Zero={exp_zero}")
            print(f"       Actual:   Res=0x{actual_res:08X}, Zero={actual_zero}")
            failed += 1

    print("=" * 70)
    print(f"Summary: {passed} PASSED, {failed} FAILED")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_tests()
    sys.exit(0 if success else 1)
