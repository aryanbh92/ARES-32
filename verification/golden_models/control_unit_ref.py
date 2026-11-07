# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      control_unit_ref.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Bit-Accurate Golden Reference Model for the Hierarchical Control Unit
#              Models Main Opcode Decoder, ALU Sub-Decoder, and Branch Condition Evaluator
# ==============================================================================

import sys

class Opcode:
    R_TYPE = 0b0110011
    I_IMM  = 0b0010011
    LOAD   = 0b0000011
    STORE  = 0b0100011
    BRANCH = 0b1100011
    JAL    = 0b1101111
    JALR   = 0b1100111
    LUI    = 0b0110111
    AUIPC  = 0b0010111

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
    val = val & 0xFFFFFFFF
    if val & (1 << 31):
        return val - (1 << 32)
    return val

def control_unit_model(opcode: int, funct3: int, funct7_b5: int, rs1_data: int, rs2_data: int):
    reg_write = False
    alu_src_b = 0 # 0: RS2, 1: IMM
    mem_read = False
    mem_write = False
    result_src = 0 # 0: ALU, 1: MEM, 2: PC4
    branch = False
    jump = False
    alu_op = AluOp.ADD

    if opcode == Opcode.R_TYPE:
        reg_write = True
        alu_src_b = 0
        result_src = 0
        if funct3 == 0:
            alu_op = AluOp.SUB if funct7_b5 else AluOp.ADD
        elif funct3 == 1: alu_op = AluOp.SLL
        elif funct3 == 2: alu_op = AluOp.SLT
        elif funct3 == 3: alu_op = AluOp.SLTU
        elif funct3 == 4: alu_op = AluOp.XOR
        elif funct3 == 5:
            alu_op = AluOp.SRA if funct7_b5 else AluOp.SRL
        elif funct3 == 6: alu_op = AluOp.OR
        elif funct3 == 7: alu_op = AluOp.AND

    elif opcode == Opcode.I_IMM:
        reg_write = True
        alu_src_b = 1
        result_src = 0
        if funct3 == 0: alu_op = AluOp.ADD
        elif funct3 == 1: alu_op = AluOp.SLL
        elif funct3 == 2: alu_op = AluOp.SLT
        elif funct3 == 3: alu_op = AluOp.SLTU
        elif funct3 == 4: alu_op = AluOp.XOR
        elif funct3 == 5:
            alu_op = AluOp.SRA if funct7_b5 else AluOp.SRL
        elif funct3 == 6: alu_op = AluOp.OR
        elif funct3 == 7: alu_op = AluOp.AND

    elif opcode == Opcode.LOAD:
        reg_write = True
        alu_src_b = 1
        mem_read = True
        result_src = 1
        alu_op = AluOp.ADD

    elif opcode == Opcode.STORE:
        alu_src_b = 1
        mem_write = True
        alu_op = AluOp.ADD

    elif opcode == Opcode.BRANCH:
        branch = True
        alu_op = AluOp.SUB

    elif opcode == Opcode.JAL:
        reg_write = True
        jump = True
        result_src = 2
        alu_op = AluOp.ADD

    elif opcode == Opcode.LUI:
        reg_write = True
        alu_src_b = 1
        alu_op = AluOp.ADD

    elif opcode == Opcode.AUIPC:
        reg_write = True
        alu_src_b = 1
        alu_op = AluOp.ADD

    # Branch evaluator
    branch_cond = False
    if funct3 == 0: branch_cond = (rs1_data == rs2_data)
    elif funct3 == 1: branch_cond = (rs1_data != rs2_data)
    elif funct3 == 4: branch_cond = (to_signed(rs1_data) < to_signed(rs2_data))
    elif funct3 == 5: branch_cond = (to_signed(rs1_data) >= to_signed(rs2_data))
    elif funct3 == 6: branch_cond = ((rs1_data & 0xFFFFFFFF) < (rs2_data & 0xFFFFFFFF))
    elif funct3 == 7: branch_cond = ((rs1_data & 0xFFFFFFFF) >= (rs2_data & 0xFFFFFFFF))

    pc_src = 1 if ((branch and branch_cond) or jump) else 0

    return {
        "reg_write": 1 if reg_write else 0,
        "alu_op": alu_op,
        "alu_src_b": alu_src_b,
        "mem_read": 1 if mem_read else 0,
        "mem_write": 1 if mem_write else 0,
        "result_src": result_src,
        "pc_src": pc_src
    }

def run_tests():
    print("=" * 70)
    print("  ARES-32: Executing Python Golden Control Unit Verification Suite")
    print("=" * 70)

    test_vectors = [
        ("R-Type: ADD", Opcode.R_TYPE, 0, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("R-Type: SUB", Opcode.R_TYPE, 0, 1, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.SUB, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("R-Type: SRA", Opcode.R_TYPE, 5, 1, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.SRA, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("I-Type: ADDI", Opcode.I_IMM, 0, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 1, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("Load: LW", Opcode.LOAD, 2, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 1, "mem_read": 1, "mem_write": 0, "result_src": 1, "pc_src": 0}),
        ("Store: SW", Opcode.STORE, 2, 0, 0, 0, 
         {"reg_write": 0, "alu_op": AluOp.ADD, "alu_src_b": 1, "mem_read": 0, "mem_write": 1, "result_src": 0, "pc_src": 0}),
        ("Branch: BEQ (Taken)", Opcode.BRANCH, 0, 0, 0x12345678, 0x12345678, 
         {"reg_write": 0, "alu_op": AluOp.SUB, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 1}),
        ("Branch: BEQ (Not Taken)", Opcode.BRANCH, 0, 0, 0x12345678, 0x99999999, 
         {"reg_write": 0, "alu_op": AluOp.SUB, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("Branch: BLT (Signed Taken)", Opcode.BRANCH, 4, 0, -5, 5, 
         {"reg_write": 0, "alu_op": AluOp.SUB, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 1}),
        ("Jump: JAL", Opcode.JAL, 0, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 0, "mem_read": 0, "mem_write": 0, "result_src": 2, "pc_src": 1}),
        ("Upper Imm: LUI", Opcode.LUI, 0, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 1, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
        ("Upper Imm: AUIPC", Opcode.AUIPC, 0, 0, 0, 0, 
         {"reg_write": 1, "alu_op": AluOp.ADD, "alu_src_b": 1, "mem_read": 0, "mem_write": 0, "result_src": 0, "pc_src": 0}),
    ]

    passed = 0
    failed = 0

    for i, (name, opc, f3, f7_b5, rs1, rs2, exp) in enumerate(test_vectors, 1):
        act = control_unit_model(opc, f3, f7_b5, rs1, rs2)
        if act == exp:
            print(f"[PASS] Test {i:02d}: {name:<35} | PC_Src: {act['pc_src']}")
            passed += 1
        else:
            print(f"[FAIL] Test {i:02d}: {name:<35}")
            print(f"       Expected: {exp}")
            print(f"       Actual:   {act}")
            failed += 1

    print("=" * 70)
    print(f"Summary: {passed} PASSED, {failed} FAILED")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_tests()
    sys.exit(0 if success else 1)
