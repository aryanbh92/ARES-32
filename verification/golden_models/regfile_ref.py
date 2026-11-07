# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      regfile_ref.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Bit-Accurate Golden Reference Model for the 32x32 RegFile
#              Simulates dual asynchronous reads, write-through bypass, and x0 immutability
# ==============================================================================

import sys

XLEN = 32
NUM_REGS = 32
MASK32 = 0xFFFFFFFF

class RegFileModel:
    def __init__(self, internal_forwarding=True):
        self.regs = [0] * NUM_REGS
        self.internal_forwarding = internal_forwarding

    def reset(self):
        self.regs = [0] * NUM_REGS

    def read_rs1(self, addr: int, rd_addr: int = 0, rd_data: int = 0, reg_write: bool = False) -> int:
        addr = addr & 0x1F
        if addr == 0:
            return 0
        if self.internal_forwarding and reg_write and (addr == (rd_addr & 0x1F)):
            return rd_data & MASK32
        return self.regs[addr]

    def read_rs2(self, addr: int, rd_addr: int = 0, rd_data: int = 0, reg_write: bool = False) -> int:
        addr = addr & 0x1F
        if addr == 0:
            return 0
        if self.internal_forwarding and reg_write and (addr == (rd_addr & 0x1F)):
            return rd_data & MASK32
        return self.regs[addr]

    def clock_edge(self, reg_write_en: bool, rd_addr: int, rd_data: int):
        rd_addr = rd_addr & 0x1F
        if reg_write_en and rd_addr != 0:
            self.regs[rd_addr] = rd_data & MASK32

def run_tests():
    print("=" * 70)
    print("  ARES-32: Executing Python Golden Register File Verification Suite")
    print("=" * 70)

    rf = RegFileModel(internal_forwarding=True)
    rf.reset()

    passed = 0
    failed = 0

    def check(test_num, name, act1, exp1, act2, exp2):
        nonlocal passed, failed
        if act1 == exp1 and act2 == exp2:
            print(f"[PASS] Test {test_num:02d}: {name:<35} | rs1: 0x{act1:08X} | rs2: 0x{act2:08X}")
            passed += 1
        else:
            print(f"[FAIL] Test {test_num:02d}: {name:<35}")
            print(f"       Expected: rs1=0x{exp1:08X}, rs2=0x{exp2:08X}")
            print(f"       Actual:   rs1=0x{act1:08X}, rs2=0x{act2:08X}")
            failed += 1

    # 1. Reset state
    check(1, "Reset: x0 == 0 and x1 == 0", rf.read_rs1(0), 0, rf.read_rs2(1), 0)

    # 2. Write to x0 (must be discarded!)
    rf.clock_edge(reg_write_en=True, rd_addr=0, rd_data=0xDEADBEEF)
    check(2, "x0 Invariant: Write DEADBEEF to x0", rf.read_rs1(0), 0, rf.read_rs2(0), 0)

    # 3. Write to x1
    rf.clock_edge(reg_write_en=True, rd_addr=1, rd_data=0x12345678)
    check(3, "Write x1: Read x1 on rs1, x0 on rs2", rf.read_rs1(1), 0x12345678, rf.read_rs2(0), 0)

    # 4. Write to x2 and dual read
    rf.clock_edge(reg_write_en=True, rd_addr=2, rd_data=0xA5A5C3C3)
    check(4, "Dual-Read: Simultaneous rs1=x1, rs2=x2", rf.read_rs1(1), 0x12345678, rf.read_rs2(2), 0xA5A5C3C3)

    # 5. Write enable disabled (x1 must not change)
    rf.clock_edge(reg_write_en=False, rd_addr=1, rd_data=0xFFFFFFFF)
    check(5, "Write Enable=0: x1 must not change", rf.read_rs1(1), 0x12345678, rf.read_rs2(2), 0xA5A5C3C3)

    # 6. Internal Forwarding (same-cycle write-through bypass)
    act_rs1 = rf.read_rs1(10, rd_addr=10, rd_data=0xCAFECAFE, reg_write=True)
    check(6, "Internal Bypass: Forwarding to rs1", act_rs1, 0xCAFECAFE, rf.read_rs2(0), 0)

    print("=" * 70)
    print(f"Summary: {passed} PASSED, {failed} FAILED")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_tests()
    sys.exit(0 if success else 1)
