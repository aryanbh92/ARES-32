// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_imm_gen_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Immediate Generator Verification Testbench
//              Validates bit-swizzling and two's complement sign-extension for
//              I, S, B, U, and J instruction immediate formats across edge vectors.
// ==============================================================================

`timescale 1ns / 1ps

module ares_imm_gen_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Testbench Signals
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] instruction;
    imm_src_e        imm_src;
    logic [XLEN-1:0] imm_ext;

    int pass_count = 0;
    int fail_count = 0;
    int test_num   = 0;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    ares_imm_gen dut (
        .instruction (instruction),
        .imm_src     (imm_src),
        .imm_ext     (imm_ext)
    );

    // -------------------------------------------------------------------------
    // Helper Check Task
    // -------------------------------------------------------------------------
    task automatic check_imm(
        input string          test_name,
        input logic [XLEN-1:0] expected_imm
    );
        test_num++;
        #5; // Wait for combinational logic propagation
        if (imm_ext === expected_imm) begin
            $display("[PASS] Test %02d: %-35s | Imm: 0x%08h (%0d)", 
                     test_num, test_name, imm_ext, $signed(imm_ext));
            pass_count++;
        end else begin
            $display("[FAIL] Test %02d: %-35s", test_num, test_name);
            $display("       Expected -> 0x%08h (%0d)", expected_imm, $signed(expected_imm));
            $display("       Actual   -> 0x%08h (%0d)", imm_ext, $signed(imm_ext));
            fail_count++;
        end
    endtask

    // -------------------------------------------------------------------------
    // Test Stimulus
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("ares_imm_gen_tb.vcd");
        $dumpvars(0, ares_imm_gen_tb);

        $display("==================================================================");
        $display("    ARES-32: Starting Immediate Generator (ImmGen) Unit Tests     ");
        $display("==================================================================");

        // 1. I-Type: Positive Immediate (addi x2, x2, 5)
        // Instruction: 0x00510113 -> imm[11:0] = 12'h005 (+5)
        instruction = 32'h00510113;
        imm_src     = IMM_I;
        check_imm("I-Type: Positive Immediate (+5)", 32'h00000005);

        // 2. I-Type: Negative Immediate (addi x2, x2, -5)
        // Instruction: 0xFFB10113 -> imm[11:0] = 12'hFFB (-5)
        instruction = 32'hFFB10113;
        imm_src     = IMM_I;
        check_imm("I-Type: Negative Sign-Ext (-5)", 32'hFFFFFFFB);

        // 3. S-Type: Store Positive Offset (sw x3, 8(x2))
        // imm[11:5] = 0000000, imm[4:0] = 01000 -> imm = 8
        // Instruction: 0x00312423
        instruction = 32'h00312423;
        imm_src     = IMM_S;
        check_imm("S-Type: Store Positive Offset (+8)", 32'h00000008);

        // 4. S-Type: Store Negative Offset (sw x3, -4(x2))
        // imm[11:5] = 1111111, imm[4:0] = 11100 -> imm = -4 (0xFFFFFFFC)
        // Instruction: 0xFE312E23
        instruction = 32'hFE312E23;
        imm_src     = IMM_S;
        check_imm("S-Type: Store Negative Offset (-4)", 32'hFFFFFFFC);

        // 5. B-Type: Branch Forward (+16 bytes)
        // imm[12]=0, imm[11]=0, imm[10:5]=000000, imm[4:1]=1000, imm[0]=0 -> +16
        // Instruction: 0x00310863
        instruction = 32'h00310863;
        imm_src     = IMM_B;
        check_imm("B-Type: Branch Forward (+16)", 32'h00000010);

        // 6. B-Type: Branch Backward (-4 bytes)
        // imm = -4 -> 0xFFFFFFFC
        // Instruction: 0xFE000EE3
        instruction = 32'hFE000EE3;
        imm_src     = IMM_B;
        check_imm("B-Type: Branch Backward (-4)", 32'hFFFFFFFC);

        // 7. U-Type: Upper Immediate (lui x1, 0x12345)
        // imm[31:12] = 0x12345, imm[11:0] = 0x000 -> 0x12345000
        // Instruction: 0x123450B7
        instruction = 32'h123450B7;
        imm_src     = IMM_U;
        check_imm("U-Type: Upper Immediate (LUI)", 32'h12345000);

        // 8. J-Type: Jump Forward (+16 bytes)
        // Instruction: 0x010000EF
        instruction = 32'h010000EF;
        imm_src     = IMM_J;
        check_imm("J-Type: Jump Forward (+16)", 32'h00000010);

        // 9. J-Type: Jump Backward (-4 bytes)
        // imm = -4 -> 0xFFFFFFFC
        // Instruction: 0xFFDFF0EF
        instruction = 32'hFFDFF0EF;
        imm_src     = IMM_J;
        check_imm("J-Type: Jump Backward (-4)", 32'hFFFFFFFC);

        // ---------------------------------------------------------------------
        // Summary
        // ---------------------------------------------------------------------
        #10;
        $display("==================================================================");
        $display("       TEST SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("==================================================================");

        if (fail_count == 0) begin
            $display(">> SUCCESS: ALL IMMEDIATE GENERATOR TESTS PASSED! <<");
        end else begin
            $display(">> ERROR: SOME IMMEDIATE GENERATOR TESTS FAILED! <<");
        end

        $finish;
    end

endmodule : ares_imm_gen_tb
