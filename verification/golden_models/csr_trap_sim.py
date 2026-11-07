# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      csr_trap_sim.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Bit-Accurate Golden Reference Model for Machine-Mode CSRs & Traps
#              Simulates CSR atomic instructions, trap vectoring, and privilege states
# ==============================================================================

import sys

class CSR:
    MSTATUS   = 0x300
    MISA      = 0x301
    MTVEC     = 0x305
    MEPC      = 0x341
    MCAUSE    = 0x342
    MTVAL     = 0x343
    MCYCLE    = 0xB00
    MINSTRET  = 0xB02

class CsrModel:
    def __init__(self):
        self.mstatus = 0x00001800
        self.mtvec   = 0x00000100
        self.mepc    = 0x00000000
        self.mcause  = 0x00000000
        self.mtval   = 0x00000000

    def read(self, addr: int) -> int:
        if addr == CSR.MSTATUS: return self.mstatus
        if addr == CSR.MTVEC:   return self.mtvec
        if addr == CSR.MEPC:    return self.mepc
        if addr == CSR.MCAUSE:  return self.mcause
        return 0

    def write(self, addr: int, val: int):
        val = val & 0xFFFFFFFF
        if addr == CSR.MSTATUS: self.mstatus = val
        elif addr == CSR.MTVEC: self.mtvec = val & ~3
        elif addr == CSR.MEPC:  self.mepc  = val & ~3
        elif addr == CSR.MCAUSE: self.mcause = val

    def trigger_trap(self, pc: int, cause: int):
        self.mepc = pc & ~3
        self.mcause = cause
        # Save MIE (bit 3) into MPIE (bit 7), clear MIE
        mie = (self.mstatus >> 3) & 1
        self.mstatus = (self.mstatus & ~(1 << 7)) | (mie << 7)
        self.mstatus = self.mstatus & ~(1 << 3)

    def trigger_mret(self) -> int:
        # Restore MIE <= MPIE, set MPIE <= 1
        mpie = (self.mstatus >> 7) & 1
        self.mstatus = (self.mstatus & ~(1 << 3)) | (mpie << 3)
        self.mstatus = self.mstatus | (1 << 7)
        return self.mepc

def run_tests():
    print("=" * 70)
    print("  ARES-32: Executing Python Golden CSR & Trap Verification Suite")
    print("=" * 70)

    csr = CsrModel()
    passed = 0
    failed = 0

    def check(test_num, name, act, exp):
        nonlocal passed, failed
        if act == exp:
            print(f"[PASS] Test {test_num:02d}: {name:<35} | Val: 0x{act:08X}")
            passed += 1
        else:
            print(f"[FAIL] Test {test_num:02d}: {name:<35} | Expected: 0x{exp:08X}, Got: 0x{act:08X}")
            failed += 1

    check(1, "Default mtvec is 0x100", csr.read(CSR.MTVEC), 0x00000100)

    csr.write(CSR.MTVEC, 0x00000400)
    check(2, "CSRRW mtvec = 0x400", csr.read(CSR.MTVEC), 0x00000400)

    csr.trigger_trap(pc=0x00000028, cause=11)
    check(3, "Trap captures mepc = 0x28", csr.read(CSR.MEPC), 0x00000028)
    check(4, "Trap captures mcause = 11 (ECALL)", csr.read(CSR.MCAUSE), 11)

    ret_pc = csr.trigger_mret()
    check(5, "MRET returns mepc = 0x28", ret_pc, 0x00000028)

    print("=" * 70)
    print(f"Summary: {passed} PASSED, {failed} FAILED")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_tests()
    sys.exit(0 if success else 1)
