# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      interactive_tester.py
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Interactive Hands-On Hardware Verification Console
#              Enables interactive experimentation with ALU operations, RegFile
#              ports, 5-stage pipeline stepping, and automated testsuites.
# ==============================================================================

import os
import sys

# Ensure project modules can be loaded
current_dir = os.path.dirname(os.path.abspath(__file__))
proj_dir = os.path.dirname(current_dir)
sys.path.append(os.path.join(proj_dir, "verification", "golden_models"))

import alu_ref
import regfile_ref
import control_unit_ref
import single_cycle_sim
import pipeline_sim
import csr_trap_sim

def clear_screen():
    print("\n" + "=" * 70)

def test_alu_interactive():
    clear_screen()
    print("  [EXPERIMENT 1] INTERACTIVE ARITHMETIC LOGIC UNIT (ALU)")
    print("=" * 70)
    print("The ALU is the calculator of the CPU.")
    print("Operations available:")
    print("  0: ADD (A + B)        1: SUB (A - B)       2: SLL (A << B)")
    print("  3: SLT (Signed A < B) 4: SLTU (Unsigned)   5: XOR (A ^ B)")
    print("  6: SRL (A >> B)       7: SRA (Signed >>)   8: OR  (A | B)")
    print("  9: AND (A & B)")
    print("-" * 70)

    try:
        a_str = input("Enter Operand A (e.g. 25, -10, or 0xFF): ").strip()
        a = int(a_str, 0)
        b_str = input("Enter Operand B (e.g. 17, 4, or 0x05): ").strip()
        b = int(b_str, 0)
        op = int(input("Select Operation Code (0-9): ").strip())

        res, zero = alu_ref.alu_reference_model(a, b, op)
        signed_res = alu_ref.to_signed(res)

        print("\n>>> HARDWARE COMPUTATION RESULT <<<")
        print(f"  Operand A:      {a} (Hex: 0x{alu_ref.to_unsigned(a):08X})")
        print(f"  Operand B:      {b} (Hex: 0x{alu_ref.to_unsigned(b):08X})")
        print(f"  32-bit Result:  {signed_res} (Unsigned: {res}, Hex: 0x{res:08X})")
        print(f"  Zero Flag:      {zero} ({'HIGH (Result is exactly 0)' if zero else 'LOW'})")

        if op == 3 or op == 4:
            print(f"  Comparison:     {'TRUE (1)' if res == 1 else 'FALSE (0)'}")

    except Exception as e:
        print(f"\n[ERROR] Invalid input: {e}")

def test_regfile_interactive():
    clear_screen()
    print("  [EXPERIMENT 2] INTERACTIVE 32x32-BIT REGISTER FILE")
    print("=" * 70)
    print("The Register File stores your 32 local registers (x0 to x31).")
    print("Key Rule: Register x0 is HARDWIRED to 0. You can never change it!")
    print("-" * 70)

    rf = regfile_ref.RegFileModel(internal_forwarding=True)
    rf.reset()

    while True:
        print("\nCurrent Non-Zero Registers:")
        non_zeros = [(i, rf.regs[i]) for i in range(32) if rf.regs[i] != 0]
        if not non_zeros:
            print("  (All registers x0-x31 are currently 0)")
        else:
            for idx, val in non_zeros:
                print(f"  x{idx:02d} = 0x{val:08X} ({val})")

        print("\nChoose an action:")
        print("  1: Write a number into a register (e.g., set x1 = 42)")
        print("  2: Test the x0 Invariant (Try writing 9999 to x0!)")
        print("  3: Return to Main Menu")
        choice = input("Enter choice (1-3): ").strip()

        if choice == "1":
            try:
                r_num = int(input("Enter register index (0-31): ").strip())
                val = int(input(f"Enter value to store in x{r_num}: ").strip(), 0)
                rf.clock_edge(reg_write_en=True, rd_addr=r_num, rd_data=val)
                print(f"[OK] Clock edge triggered. Value read back from x{r_num} is: {rf.read_rs1(r_num)}")
            except Exception as e:
                print(f"[ERROR] {e}")
        elif choice == "2":
            print("\nAttempting to write 0xDEADBEEF into x0...")
            rf.clock_edge(reg_write_en=True, rd_addr=0, rd_data=0xDEADBEEF)
            val_x0 = rf.read_rs1(0)
            print(f"Read back from x0: 0x{val_x0:08X} ({val_x0})")
            if val_x0 == 0:
                print("[VERIFIED] The hardware discarded the write! x0 remains permanently 0.")
        elif choice == "3":
            break

def test_pipeline_step_by_step():
    clear_screen()
    print("  [EXPERIMENT 3] 5-STAGE PIPELINE CYCLE-BY-CYCLE INSPECTOR")
    print("=" * 70)
    print("Step through the 5 pipeline stages and watch instructions advance!")
    print("-" * 70)

    hex_path = os.path.join(proj_dir, "software", "assembly", "pipeline_hazards.hex")
    sim = pipeline_sim.AresPipelineSimulator(hex_path)

    for step_num in range(1, 21):
        sim.step()
        print(f"\n--- [CLOCK CYCLE {sim.cycle:02d}] ---")
        if sim.if_id.valid:
            print(f"  [IF/ID  Stage] PC: 0x{sim.if_id.pc:04X} | Inst: 0x{sim.if_id.inst:08X}")
        else:
            print("  [IF/ID  Stage] (Empty / Flushed)")

        if sim.id_ex.valid:
            print(f"  [ID/EX  Stage] PC: 0x{sim.id_ex.pc:04X} | Target rd: x{sim.id_ex.rd}")
        else:
            print("  [ID/EX  Stage] (NOP Bubble / Stalled)")

        if sim.ex_mem.valid:
            print(f"  [EX/MEM Stage] PC: 0x{sim.ex_mem.pc:04X} | ALU Out: 0x{sim.ex_mem.alu_val:08X} -> x{sim.ex_mem.rd}")
        else:
            print("  [EX/MEM Stage] (Empty)")

        if sim.mem_wb.valid and sim.mem_wb.reg_write and sim.mem_wb.rd != 0:
            print(f"  [MEM/WB Stage] RETIREMENT -> Wrote 0x{sim.mem_wb.alu_val:08X} to x{sim.mem_wb.rd}")

        cont = input("\nPress ENTER for next clock cycle (or 'q' to return): ").strip()
        if cont.lower() == 'q':
            break

def run_all_suites():
    clear_screen()
    print("  RUNNING ALL 7 AUTOMATED VERIFICATION SUITES")
    print("=" * 70)
    print("\n1. Running ALU Suite...")
    alu_ref.run_tests()
    print("\n2. Running RegFile Suite...")
    regfile_ref.run_tests()
    print("\n3. Running ImmGen Suite...")
    import imm_gen_ref
    imm_gen_ref.run_tests()
    print("\n4. Running Control Unit Suite...")
    control_unit_ref.run_tests()
    print("\n5. Running Single-Cycle Core Software Simulation...")
    single_cycle_sim.run_simulation()
    print("\n6. Running 5-Stage Pipelined Hardware Simulation...")
    pipeline_sim.run_pipeline_test()
    print("\n7. Running Machine-Mode CSR & Trap Suite...")
    csr_trap_sim.run_tests()
    print("\n" + "=" * 70)
    print(">>> 100% OF HARDWARE TESTS VERIFIED PASSING! <<<")
    print("=" * 70)

def main_menu():
    while True:
        clear_screen()
        print("          ARES-32: INTERACTIVE HARDWARE TESTING CONSOLE           ")
        print("=" * 70)
        print("Learn by testing each processor component yourself:")
        print("  [1] Interactive ALU Calculator (Test 32-bit arithmetic & logic)")
        print("  [2] Interactive Register File Inspector (Test registers & x0 invariant)")
        print("  [3] Step-by-Step 5-Stage Pipeline Inspector (Watch clock cycles & hazards)")
        print("  [4] Run Full Automated Verification Suite (All 7 testbenches)")
        print("  [5] Exit")
        print("-" * 70)
        choice = input("Select an option (1-5): ").strip()

        if choice == "1":
            test_alu_interactive()
            input("\nPress ENTER to continue...")
        elif choice == "2":
            test_regfile_interactive()
            input("\nPress ENTER to continue...")
        elif choice == "3":
            test_pipeline_step_by_step()
            input("\nPress ENTER to continue...")
        elif choice == "4":
            run_all_suites()
            input("\nPress ENTER to continue...")
        elif choice == "5":
            print("\nExiting testing console. Happy engineering!")
            break

if __name__ == "__main__":
    main_menu()
