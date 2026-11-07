# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      pipeline_sim.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Cycle-Accurate 5-Stage Pipeline Simulator with Hazards & Forwarding
#              Models IF, ID, EX, MEM, WB with EX-to-EX/MEM-to-EX forwarding,
#              load-use stall injection, and branch flush handling
# ==============================================================================

import os
import sys

XLEN = 32
MASK32 = 0xFFFFFFFF

class PipeStage:
    def __init__(self):
        self.valid = False
        self.pc = 0
        self.inst = 0x00000013 # NOP
        self.rd = 0
        self.rs1 = 0
        self.rs2 = 0
        self.imm = 0
        self.funct3 = 0
        self.opcode = 0x13
        self.reg_write = False
        self.mem_read = False
        self.mem_write = False
        self.branch = False
        self.jump = False
        self.alu_val = 0
        self.rs1_val = 0
        self.rs2_val = 0
        self.alu_op = 0

class AresPipelineSimulator:
    def __init__(self, hex_file: str):
        self.imem = []
        self.load_imem(hex_file)
        self.dmem = bytearray(4096)
        self.regs = [0] * 32
        self.pc = 0
        self.cycle = 0

        # Pipeline Registers
        self.if_id  = PipeStage()
        self.id_ex  = PipeStage()
        self.ex_mem = PipeStage()
        self.mem_wb = PipeStage()

        # Stats
        self.stalls = 0
        self.flushes = 0

    def load_imem(self, hex_file: str):
        with open(hex_file, "r") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#"):
                    self.imem.append(int(line, 16))

    def step(self):
        self.cycle += 1

        # ---------------------------------------------------------------------
        # 1. WRITEBACK (WB) Stage
        # ---------------------------------------------------------------------
        if self.mem_wb.valid and self.mem_wb.reg_write and self.mem_wb.rd != 0:
            self.regs[self.mem_wb.rd] = self.mem_wb.alu_val & MASK32
            self.regs[0] = 0

        # ---------------------------------------------------------------------
        # 2. MEMORY (MEM) Stage
        # ---------------------------------------------------------------------
        mem_wb_next = PipeStage()
        if self.ex_mem.valid:
            mem_wb_next.valid = True
            mem_wb_next.pc = self.ex_mem.pc
            mem_wb_next.rd = self.ex_mem.rd
            mem_wb_next.reg_write = self.ex_mem.reg_write
            mem_wb_next.alu_val = self.ex_mem.alu_val

            if self.ex_mem.mem_write:
                addr = self.ex_mem.alu_val & 0xFFF
                val = self.ex_mem.rs2_val
                for b in range(4):
                    self.dmem[addr+b] = (val >> (b * 8)) & 0xFF

            elif self.ex_mem.mem_read:
                addr = self.ex_mem.alu_val & 0xFFF
                val = self.dmem[addr] | (self.dmem[addr+1] << 8) | (self.dmem[addr+2] << 16) | (self.dmem[addr+3] << 24)
                mem_wb_next.alu_val = val

        # ---------------------------------------------------------------------
        # 3. EXECUTE (EX) Stage & Forwarding
        # ---------------------------------------------------------------------
        ex_mem_next = PipeStage()
        branch_taken = False
        target_pc = 0

        if self.id_ex.valid:
            # Forwarding for Operand A
            val_a = self.id_ex.rs1_val
            if self.ex_mem.valid and self.ex_mem.reg_write and self.ex_mem.rd != 0 and self.ex_mem.rd == self.id_ex.rs1:
                val_a = self.ex_mem.alu_val # EX-to-EX
            elif self.mem_wb.valid and self.mem_wb.reg_write and self.mem_wb.rd != 0 and self.mem_wb.rd == self.id_ex.rs1:
                val_a = self.mem_wb.alu_val # MEM-to-EX

            # Forwarding for Operand B
            val_b = self.id_ex.rs2_val
            if self.ex_mem.valid and self.ex_mem.reg_write and self.ex_mem.rd != 0 and self.ex_mem.rd == self.id_ex.rs2:
                val_b = self.ex_mem.alu_val # EX-to-EX
            elif self.mem_wb.valid and self.mem_wb.reg_write and self.mem_wb.rd != 0 and self.mem_wb.rd == self.id_ex.rs2:
                val_b = self.mem_wb.alu_val # MEM-to-EX

            # Compute ALU Result
            alu_in_a = val_a
            alu_in_b = self.id_ex.imm if (self.id_ex.opcode in [0x13, 0x03, 0x23]) else val_b

            if self.id_ex.alu_op == 1: # SUB
                alu_res = alu_in_a - alu_in_b
            else: # ADD
                alu_res = alu_in_a + alu_in_b

            ex_mem_next.valid = True
            ex_mem_next.pc = self.id_ex.pc
            ex_mem_next.rd = self.id_ex.rd
            ex_mem_next.reg_write = self.id_ex.reg_write
            ex_mem_next.mem_read = self.id_ex.mem_read
            ex_mem_next.mem_write = self.id_ex.mem_write
            ex_mem_next.alu_val = (self.id_ex.pc + 4) if self.id_ex.jump else alu_res
            ex_mem_next.rs2_val = val_b

            # Branch Resolution
            if self.id_ex.branch and (val_a == val_b):
                branch_taken = True
                target_pc = self.id_ex.pc + self.id_ex.imm
            elif self.id_ex.jump:
                branch_taken = True
                target_pc = self.id_ex.pc + self.id_ex.imm

        # ---------------------------------------------------------------------
        # 4. HAZARD DETECTION (Stall on Load-Use)
        # ---------------------------------------------------------------------
        stall = False
        if self.id_ex.valid and self.id_ex.mem_read and self.id_ex.rd != 0:
            if self.if_id.valid and (self.id_ex.rd == self.if_id.rs1 or self.id_ex.rd == self.if_id.rs2):
                stall = True
                self.stalls += 1

        # ---------------------------------------------------------------------
        # 5. DECODE (ID) Stage
        # ---------------------------------------------------------------------
        id_ex_next = PipeStage()
        if branch_taken:
            # Control hazard: Flush ID stage
            id_ex_next.valid = False
            self.flushes += 1
        elif stall:
            # Load-Use hazard: Inject bubble into EX
            id_ex_next.valid = False
        elif self.if_id.valid:
            inst = self.if_id.inst
            opcode = inst & 0x7F
            rd = (inst >> 7) & 0x1F
            funct3 = (inst >> 12) & 0x07
            rs1 = (inst >> 15) & 0x1F
            rs2 = (inst >> 20) & 0x1F
            funct7 = (inst >> 25) & 0x7F

            id_ex_next.valid = True
            id_ex_next.pc = self.if_id.pc
            id_ex_next.inst = inst
            id_ex_next.rd = rd
            id_ex_next.rs1 = rs1
            id_ex_next.rs2 = rs2
            id_ex_next.opcode = opcode
            id_ex_next.funct3 = funct3
            id_ex_next.rs1_val = self.regs[rs1]
            id_ex_next.rs2_val = self.regs[rs2]

            # Internal Register File forwarding (WB to ID bypass)
            if self.mem_wb.valid and self.mem_wb.reg_write and self.mem_wb.rd != 0:
                if self.mem_wb.rd == rs1: id_ex_next.rs1_val = self.mem_wb.alu_val
                if self.mem_wb.rd == rs2: id_ex_next.rs2_val = self.mem_wb.alu_val

            if opcode == 0x33: # R-Type
                id_ex_next.reg_write = True
                id_ex_next.alu_op = 1 if (funct7 & 0x20) else 0
            elif opcode == 0x13: # I-Type
                id_ex_next.reg_write = True
                imm = (inst >> 20) & 0xFFF
                id_ex_next.imm = imm - 0x1000 if (imm & 0x800) else imm
            elif opcode == 0x23: # Store
                id_ex_next.mem_write = True
                imm = (((inst >> 25) & 0x7F) << 5) | ((inst >> 7) & 0x1F)
                id_ex_next.imm = imm - 0x1000 if (imm & 0x800) else imm
            elif opcode == 0x03: # Load
                id_ex_next.reg_write = True
                id_ex_next.mem_read = True
                imm = (inst >> 20) & 0xFFF
                id_ex_next.imm = imm - 0x1000 if (imm & 0x800) else imm
            elif opcode == 0x63: # Branch
                id_ex_next.branch = True
                imm = (((inst >> 31) & 1) << 12) | (((inst >> 7) & 1) << 11) | (((inst >> 25) & 0x3F) << 5) | (((inst >> 8) & 0xF) << 1)
                id_ex_next.imm = imm - 0x2000 if (imm & 0x1000) else imm
            elif opcode == 0x6F: # JAL
                id_ex_next.reg_write = True
                id_ex_next.jump = True
                imm = (((inst >> 31) & 1) << 20) | (((inst >> 12) & 0xFF) << 12) | (((inst >> 20) & 1) << 11) | (((inst >> 21) & 0x3FF) << 1)
                id_ex_next.imm = imm - 0x200000 if (imm & 0x100000) else imm

        # ---------------------------------------------------------------------
        # 6. FETCH (IF) Stage
        # ---------------------------------------------------------------------
        if_id_next = PipeStage()
        if branch_taken:
            self.pc = target_pc
            if_id_next.valid = False # Flush instruction fetched behind branch
        elif stall:
            if_id_next = self.if_id # Hold instruction in IF/ID
        else:
            pc_idx = self.pc >> 2
            if pc_idx < len(self.imem):
                if_id_next.valid = True
                if_id_next.pc = self.pc
                inst = self.imem[pc_idx]
                if_id_next.inst = inst
                if_id_next.rs1 = (inst >> 15) & 0x1F
                if_id_next.rs2 = (inst >> 20) & 0x1F
                self.pc += 4
            else:
                if_id_next.valid = False

        # Advance Pipeline Registers
        self.mem_wb = mem_wb_next
        self.ex_mem = ex_mem_next
        self.id_ex  = id_ex_next
        self.if_id  = if_id_next

        return True

def run_pipeline_test():
    golden_dir = os.path.dirname(os.path.abspath(__file__))
    proj_dir = os.path.dirname(os.path.dirname(golden_dir))
    hex_path = os.path.join(proj_dir, "software", "assembly", "pipeline_hazards.hex")

    sim = AresPipelineSimulator(hex_path)
    print("=" * 70)
    print("  ARES-32: Executing 5-Stage Pipelined Hardware Simulator")
    print("=" * 70)

    for _ in range(40):
        sim.step()

    print(f"\nExecution finished in {sim.cycle} clock cycles.")
    print(f"Total Load-Use Stalls Injected: {sim.stalls} cycles")
    print(f"Total Branch/Jump Flushes:     {sim.flushes} events")
    print("=" * 70)
    print("Architectural Register File State:")
    print(f"  x01 = 0x{sim.regs[1]:08X} ({sim.regs[1]}) [Expected: 10]")
    print(f"  x02 = 0x{sim.regs[2]:08X} ({sim.regs[2]}) [Expected: 20]")
    print(f"  x03 = 0x{sim.regs[3]:08X} ({sim.regs[3]}) [Expected: 30 - Forwarded]")
    print(f"  x04 = 0x{sim.regs[4]:08X} ({sim.regs[4]}) [Expected: 40 - EX-to-EX Forwarded]")
    print(f"  x05 = 0x{sim.regs[5]:08X} ({sim.regs[5]}) [Expected: 10 - MEM-to-EX Forwarded]")
    print(f"  x06 = 0x{sim.regs[6]:08X} ({sim.regs[6]}) [Expected: 40 - Loaded from DMEM]")
    print(f"  x07 = 0x{sim.regs[7]:08X} ({sim.regs[7]}) [Expected: 50 - Post Load-Use Stall]")
    print(f"  x08 = 0x{sim.regs[8]:08X} ({sim.regs[8]}) [Expected: 0  - Flushed Branch Shadow]")
    print(f"  x09 = 0x{sim.regs[9]:08X} ({sim.regs[9]}) [Expected: 0  - Flushed Branch Shadow]")
    print(f"  x10 = 0x{sim.regs[10]:08X} ({sim.regs[10]}) [Expected: 77 - Branch Target Reached]")
    print(f"  x11 = 0x{sim.regs[11]:08X} ({sim.regs[11]}) [Expected: 52 - JAL Return PC+4]")
    print(f"  x12 = 0x{sim.regs[12]:08X} ({sim.regs[12]}) [Expected: 0  - Flushed JAL Shadow]")
    print(f"  x13 = 0x{sim.regs[13]:08X} ({sim.regs[13]}) [Expected: 42 - JAL Target Reached]")

    # Assertions
    assert sim.regs[3] == 30, f"x3 mismatch: {sim.regs[3]}"
    assert sim.regs[4] == 40, f"x4 mismatch: {sim.regs[4]}"
    assert sim.regs[5] == 10, f"x5 mismatch: {sim.regs[5]}"
    assert sim.regs[6] == 40, f"x6 mismatch: {sim.regs[6]}"
    assert sim.regs[7] == 50, f"x7 mismatch: {sim.regs[7]}"
    assert sim.regs[8] == 0,  f"x8 was NOT flushed! Value: {sim.regs[8]}"
    assert sim.regs[9] == 0,  f"x9 was NOT flushed! Value: {sim.regs[9]}"
    assert sim.regs[10] == 77, f"x10 branch target mismatch: {sim.regs[10]}"
    assert sim.regs[11] == 52, f"x11 JAL return mismatch: {sim.regs[11]}"
    assert sim.regs[12] == 0,  f"x12 was NOT flushed! Value: {sim.regs[12]}"
    assert sim.regs[13] == 42, f"x13 JAL target mismatch: {sim.regs[13]}"

    print("\n>> ALL PIPELINE HAZARD & FORWARDING ASSERTIONS PASSED! <<")
    print("=" * 70)

if __name__ == "__main__":
    run_pipeline_test()
