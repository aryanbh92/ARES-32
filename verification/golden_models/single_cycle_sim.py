# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      single_cycle_sim.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Instruction-Accurate Architectural Simulator for Single-Cycle Core
#              Executes assembled machine programs and logs full register/memory state
# ==============================================================================

import os
import sys

XLEN = 32
MASK32 = 0xFFFFFFFF

class AresSimulator:
    def __init__(self, hex_file: str):
        self.pc = 0
        self.regs = [0] * 32
        self.dmem = bytearray(4096)
        self.imem = []
        self.load_imem(hex_file)
        self.cycle_count = 0
        self.history = []

    def load_imem(self, hex_file: str):
        with open(hex_file, "r") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#"):
                    self.imem.append(int(line, 16))

    def step(self):
        pc_idx = self.pc >> 2
        if pc_idx >= len(self.imem):
            return False

        inst = self.imem[pc_idx]
        opcode = inst & 0x7F
        rd     = (inst >> 7) & 0x1F
        funct3 = (inst >> 12) & 0x07
        rs1    = (inst >> 15) & 0x1F
        rs2    = (inst >> 20) & 0x1F
        funct7 = (inst >> 25) & 0x7F

        next_pc = self.pc + 4
        reg_write = False
        write_val = 0

        # R-Type
        if opcode == 0x33:
            reg_write = True
            v1 = self.regs[rs1]
            v2 = self.regs[rs2]
            if funct3 == 0:
                write_val = (v1 - v2) if (funct7 & 0x20) else (v1 + v2)
            elif funct3 == 1: write_val = (v1 << (v2 & 0x1F))
            elif funct3 == 2:
                s1 = v1 - (1 << 32) if (v1 & (1 << 31)) else v1
                s2 = v2 - (1 << 32) if (v2 & (1 << 31)) else v2
                write_val = 1 if s1 < s2 else 0
            elif funct3 == 4: write_val = v1 ^ v2
            elif funct3 == 5:
                if funct7 & 0x20:
                    s1 = v1 - (1 << 32) if (v1 & (1 << 31)) else v1
                    write_val = s1 >> (v2 & 0x1F)
                else:
                    write_val = v1 >> (v2 & 0x1F)
            elif funct3 == 6: write_val = v1 | v2
            elif funct3 == 7: write_val = v1 & v2

        # I-Type Arithmetic
        elif opcode == 0x13:
            reg_write = True
            imm_12 = (inst >> 20) & 0xFFF
            if imm_12 & 0x800: imm_12 -= 0x1000
            v1 = self.regs[rs1]
            if funct3 == 0: write_val = v1 + imm_12
            elif funct3 == 4: write_val = v1 ^ (imm_12 & MASK32)
            elif funct3 == 6: write_val = v1 | (imm_12 & MASK32)
            elif funct3 == 7: write_val = v1 & (imm_12 & MASK32)

        # Store Instructions
        elif opcode == 0x23:
            imm_12 = (((inst >> 25) & 0x7F) << 5) | ((inst >> 7) & 0x1F)
            if imm_12 & 0x800: imm_12 -= 0x1000
            addr = (self.regs[rs1] + imm_12) & 0xFFF
            val = self.regs[rs2]
            if funct3 == 0: # SB
                self.dmem[addr] = val & 0xFF
            elif funct3 == 1: # SH
                self.dmem[addr]   = val & 0xFF
                self.dmem[addr+1] = (val >> 8) & 0xFF
            elif funct3 == 2: # SW
                for b in range(4):
                    self.dmem[addr+b] = (val >> (b * 8)) & 0xFF

        # Load Instructions
        elif opcode == 0x03:
            reg_write = True
            imm_12 = (inst >> 20) & 0xFFF
            if imm_12 & 0x800: imm_12 -= 0x1000
            addr = (self.regs[rs1] + imm_12) & 0xFFF
            if funct3 == 0: # LB
                b = self.dmem[addr]
                write_val = b - 0x100 if (b & 0x80) else b
            elif funct3 == 2: # LW
                write_val = self.dmem[addr] | (self.dmem[addr+1] << 8) | (self.dmem[addr+2] << 16) | (self.dmem[addr+3] << 24)
            elif funct3 == 4: # LBU
                write_val = self.dmem[addr]

        # Branch Instructions
        elif opcode == 0x63:
            imm_13 = (((inst >> 31) & 1) << 12) | (((inst >> 7) & 1) << 11) | (((inst >> 25) & 0x3F) << 5) | (((inst >> 8) & 0xF) << 1)
            if imm_13 & 0x1000: imm_13 -= 0x2000
            taken = False
            v1 = self.regs[rs1]
            v2 = self.regs[rs2]
            if funct3 == 0: taken = (v1 == v2) # BEQ
            elif funct3 == 1: taken = (v1 != v2) # BNE
            if taken:
                next_pc = self.pc + imm_13

        # Jump JAL
        elif opcode == 0x6F:
            reg_write = True
            write_val = self.pc + 4
            imm_21 = (((inst >> 31) & 1) << 20) | (((inst >> 12) & 0xFF) << 12) | (((inst >> 20) & 1) << 11) | (((inst >> 21) & 0x3FF) << 1)
            if imm_21 & 0x100000: imm_21 -= 0x200000
            next_pc = self.pc + imm_21

        # Commit Register Write
        if reg_write and rd != 0:
            self.regs[rd] = write_val & MASK32

        self.regs[0] = 0 # Enforce x0 = 0 invariant
        self.history.append((self.pc, inst, rd if reg_write else 0, write_val & MASK32 if reg_write else 0))
        self.pc = next_pc
        self.cycle_count += 1
        return True

def run_simulation():
    golden_models_dir = os.path.dirname(os.path.abspath(__file__))
    verification_dir = os.path.dirname(golden_models_dir)
    proj_dir = os.path.dirname(verification_dir)
    hex_path = os.path.join(proj_dir, "software", "assembly", "test_program.hex")

    sim = AresSimulator(hex_path)
    print("=" * 70)
    print("  ARES-32: Executing Single-Cycle Core Software Simulation")
    print("=" * 70)

    max_cycles = 100
    while sim.step() and sim.cycle_count < max_cycles:
        if sim.pc >= len(sim.imem) * 4:
            break

    print(f"\nExecution terminated after {sim.cycle_count} cycles.")
    print("=" * 70)
    print("Architectural Register File State:")
    for r in range(12):
        print(f"  x{r:02d} = 0x{sim.regs[r]:08X} ({sim.regs[r]})")

    print("\nData Memory State:")
    w0 = sim.dmem[0] | (sim.dmem[1] << 8) | (sim.dmem[2] << 16) | (sim.dmem[3] << 24)
    w4 = sim.dmem[4]
    w8 = sim.dmem[8] | (sim.dmem[9] << 8) | (sim.dmem[10] << 16) | (sim.dmem[11] << 24)
    print(f"  mem[0x00] (SW Word)  = 0x{w0:08X} (Expected: 30)")
    print(f"  mem[0x04] (SB Byte)  = 0x{w4:02X}       (Expected: 10)")
    print(f"  mem[0x08] (Loop Sum) = 0x{w8:08X} (Expected: 15)")

    # Assertions
    assert sim.regs[1] == 10, f"x1 mismatch: {sim.regs[1]}"
    assert sim.regs[2] == 20, f"x2 mismatch: {sim.regs[2]}"
    assert sim.regs[3] == 30, f"x3 mismatch: {sim.regs[3]}"
    assert sim.regs[4] == 10, f"x4 mismatch: {sim.regs[4]}"
    assert sim.regs[5] == 30, f"x5 mismatch (LW): {sim.regs[5]}"
    assert sim.regs[6] == 10, f"x6 mismatch (LBU): {sim.regs[6]}"
    assert sim.regs[8] == 15, f"x8 mismatch (Loop Sum 5+4+3+2+1): {sim.regs[8]}"
    assert sim.regs[10] == 0, f"x10 should be 0 (JAL skipped instruction): {sim.regs[10]}"
    assert sim.regs[11] == 42, f"x11 mismatch (JAL target reached): {sim.regs[11]}"

    print("\n>> ALL ARCHITECTURAL ASSERTIONS PASSED! <<")
    print("=" * 70)

if __name__ == "__main__":
    run_simulation()
