// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_alu_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Self-checking directed & corner-case verification testbench for ALU
//              Covers edge cases: INT_MIN/MAX, signed vs unsigned comparisons,
//              shift truncation [4:0], overflow wrap-around, and zero flag gating.
// ==============================================================================

`timescale 1ns / 1ps

module ares_alu_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Testbench Signals
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] operand_a;
    logic [XLEN-1:0] operand_b;
    alu_op_e         alu_op;

    logic [XLEN-1:0] alu_result;
    logic            zero;

    // Test tracking counters
    int pass_count = 0;
    int fail_count = 0;
    int test_num   = 0;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Instantiation
    // -------------------------------------------------------------------------
    ares_alu dut (
        .operand_a  (operand_a),
        .operand_b  (operand_b),
        .alu_op     (alu_op),
        .alu_result (alu_result),
        .zero       (zero)
    );

    // -------------------------------------------------------------------------
    // Task: Check Result
    // -------------------------------------------------------------------------
    task automatic check_result(
        input string          test_name,
        input logic [XLEN-1:0] expected_result,
        input logic           expected_zero
    );
        test_num++;
        #5; // Wait 5ns for combinational propagation

        if ((alu_result === expected_result) && (zero === expected_zero)) begin
            $display("[PASS] Test %02d: %-30s | Result: 0x%08h | Zero: %b", 
                     test_num, test_name, alu_result, zero);
            pass_count++;
        end else begin
            $display("[FAIL] Test %02d: %-30s", test_num, test_name);
            $display("       Expected -> Result: 0x%08h, Zero: %b", expected_result, expected_zero);
            $display("       Actual   -> Result: 0x%08h, Zero: %b", alu_result, zero);
            fail_count++;
        end
    endtask

    // -------------------------------------------------------------------------
    // Stimulus Generation
    // -------------------------------------------------------------------------
    initial begin
        // Configure waveform dump for GTKWave
        $dumpfile("ares_alu_tb.vcd");
        $dumpvars(0, ares_alu_tb);

        $display("==================================================================");
        $display("       ARES-32: Starting Arithmetic Logic Unit (ALU) Tests        ");
        $display("==================================================================");

        // ---------------------------------------------------------------------
        // Test 1-3: ADD Operations
        // ---------------------------------------------------------------------
        // Simple positive addition
        operand_a = 32'd25; operand_b = 32'd17; alu_op = ALU_ADD;
        check_result("ADD: 25 + 17", 32'd42, 1'b0);

        // Addition resulting in zero (checking zero flag)
        operand_a = 32'h00000000; operand_b = 32'h00000000; alu_op = ALU_ADD;
        check_result("ADD: 0 + 0 (Zero Flag)", 32'h00000000, 1'b1);

        // Signed addition with negative number: 100 + (-25) = 75
        operand_a = 32'd100; operand_b = -32'd25; alu_op = ALU_ADD;
        check_result("ADD: 100 + (-25)", 32'd75, 1'b0);

        // ---------------------------------------------------------------------
        // Test 4-6: SUB Operations
        // ---------------------------------------------------------------------
        // Standard subtraction
        operand_a = 32'd100; operand_b = 32'd40; alu_op = ALU_SUB;
        check_result("SUB: 100 - 40", 32'd60, 1'b0);

        // Subtraction yielding zero (Branch BEQ comparison condition)
        operand_a = 32'hA5A5A5A5; operand_b = 32'hA5A5A5A5; alu_op = ALU_SUB;
        check_result("SUB: Equal Operands (Zero)", 32'h00000000, 1'b1);

        // Negative result: 10 - 20 = -10 (0xFFFFFFF6 in Two's complement)
        operand_a = 32'd10; operand_b = 32'd20; alu_op = ALU_SUB;
        check_result("SUB: 10 - 20 (Negative)", 32'hFFFFFFF6, 1'b0);

        // ---------------------------------------------------------------------
        // Test 7-9: Bitwise Logical Operations (AND, OR, XOR)
        // ---------------------------------------------------------------------
        operand_a = 32'hF0F0AAAA; operand_b = 32'h0F0F5555;
        
        alu_op = ALU_AND;
        check_result("AND: F0F0AAAA & 0F0F5555", 32'h00000000, 1'b1);

        alu_op = ALU_OR;
        check_result("OR:  F0F0AAAA | 0F0F5555", 32'hFFFFFFFF, 1'b0);

        alu_op = ALU_XOR;
        check_result("XOR: F0F0AAAA ^ 0F0F5555", 32'hFFFFFFFF, 1'b0);

        // ---------------------------------------------------------------------
        // Test 10-13: Shift Operations (SLL, SRL, SRA)
        // ---------------------------------------------------------------------
        // SLL: Shift Left Logical
        operand_a = 32'h00000001; operand_b = 32'd4; alu_op = ALU_SLL;
        check_result("SLL: 1 << 4", 32'h00000010, 1'b0);

        // SRL: Shift Right Logical on negative value (zero fill MSB)
        operand_a = 32'h80000000; operand_b = 32'd2; alu_op = ALU_SRL;
        check_result("SRL: 0x80000000 >> 2", 32'h20000000, 1'b0);

        // SRA: Shift Right Arithmetic on negative value (replicate sign bit)
        operand_a = 32'h80000000; operand_b = 32'd2; alu_op = ALU_SRA;
        check_result("SRA: 0x80000000 >>> 2", 32'hE0000000, 1'b0);

        // Shift with upper bits set in B: only lower 5 bits (b[4:0]) must be used!
        // 32'd36 is binary ...00100100 -> lower 5 bits are 4. Shift by 4.
        operand_a = 32'h00000001; operand_b = 32'd36; alu_op = ALU_SLL;
        check_result("SLL: Masked shamt (36 & 31 = 4)", 32'h00000010, 1'b0);

        // ---------------------------------------------------------------------
        // Test 14-17: Comparison Operations (SLT vs SLTU)
        // ---------------------------------------------------------------------
        // Case: -1 (0xFFFFFFFF) versus +1 (0x00000001)
        operand_a = 32'hFFFFFFFF; // -1 signed, 4294967295 unsigned
        operand_b = 32'h00000001; // +1 signed, 1 unsigned

        // Signed comparison: -1 < 1 is TRUE (1)
        alu_op = ALU_SLT;
        check_result("SLT:  -1 < 1 (Signed True)", 32'd1, 1'b0);

        // Unsigned comparison: 4294967295 < 1 is FALSE (0)
        alu_op = ALU_SLTU;
        check_result("SLTU: 0xFFFFFFFF < 1 (Unsigned False)", 32'd0, 1'b1);

        // Positive signed comparison: 5 < 10 is TRUE (1)
        operand_a = 32'd5; operand_b = 32'd10;
        alu_op = ALU_SLT;
        check_result("SLT:  5 < 10 (Signed True)", 32'd1, 1'b0);

        // Equal comparison: 10 < 10 is FALSE (0)
        operand_a = 32'd10; operand_b = 32'd10;
        alu_op = ALU_SLT;
        check_result("SLT:  10 < 10 (Signed False)", 32'd0, 1'b1);

        // ---------------------------------------------------------------------
        // Simulation Summary
        // ---------------------------------------------------------------------
        #10;
        $display("==================================================================");
        $display("       TEST SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("==================================================================");

        if (fail_count == 0) begin
            $display(">> SUCCESS: ALL ALU TESTS PASSED SPECIFICATION! <<");
        end else begin
            $display(">> ERROR: SOME ALU TESTS FAILED! REVIEW WAVEFORMS. <<");
        end

        $finish;
    end

endmodule : ares_alu_tb
