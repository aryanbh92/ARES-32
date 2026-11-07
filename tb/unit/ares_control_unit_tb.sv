// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_control_unit_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Two-Level Hierarchical Instruction Decoder Verification Testbench
//              Validates main opcode decoding, ALU sub-decoding (funct3/funct7),
//              and branch comparison condition evaluator across RV32I opcodes.
// ==============================================================================

`timescale 1ns / 1ps

module ares_control_unit_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Testbench Signals
    // -------------------------------------------------------------------------
    logic [6:0]      opcode;
    logic [2:0]      funct3;
    logic            funct7_b5;
    logic [XLEN-1:0] rs1_data;
    logic [XLEN-1:0] rs2_data;

    logic            reg_write;
    imm_src_e        imm_src;
    alu_src_a_e      alu_src_a;
    alu_src_b_e      alu_src_b;
    alu_op_e         alu_op;
    logic            mem_read;
    logic            mem_write;
    result_src_e     result_src;
    logic            pc_src;
    logic            jalr;
    logic            is_illegal_inst;

    int pass_count = 0;
    int fail_count = 0;
    int test_num   = 0;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    ares_control_unit dut (
        .opcode          (opcode),
        .funct3          (funct3),
        .funct7_b5       (funct7_b5),
        .rs1_data        (rs1_data),
        .rs2_data        (rs2_data),
        .reg_write       (reg_write),
        .imm_src         (imm_src),
        .alu_src_a       (alu_src_a),
        .alu_src_b       (alu_src_b),
        .alu_op          (alu_op),
        .mem_read        (mem_read),
        .mem_write       (mem_write),
        .result_src      (result_src),
        .pc_src          (pc_src),
        .jalr            (jalr),
        .is_illegal_inst (is_illegal_inst)
    );

    // -------------------------------------------------------------------------
    // Helper Check Task
    // -------------------------------------------------------------------------
    task automatic check_ctrl(
        input string       test_name,
        input logic        exp_reg_write,
        input alu_op_e     exp_alu_op,
        input alu_src_b_e  exp_alu_src_b,
        input logic        exp_mem_read,
        input logic        exp_mem_write,
        input result_src_e exp_result_src,
        input logic        exp_pc_src
    );
        test_num++;
        #5; // Wait for combinational propagation

        if ((reg_write === exp_reg_write) &&
            (alu_op === exp_alu_op) &&
            (alu_src_b === exp_alu_src_b) &&
            (mem_read === exp_mem_read) &&
            (mem_write === exp_mem_write) &&
            (result_src === exp_result_src) &&
            (pc_src === exp_pc_src)) begin
            $display("[PASS] Test %02d: %-35s | ALUOp: %-8s | PC_Src: %b", 
                     test_num, test_name, alu_op.name(), pc_src);
            pass_count++;
        end else begin
            $display("[FAIL] Test %02d: %-35s", test_num, test_name);
            $display("       Expected -> RegWrite:%b, ALUOp:%-8s, ALUSrcB:%b, MemR:%b, MemW:%b, ResSrc:%b, PCSrc:%b",
                     exp_reg_write, exp_alu_op.name(), exp_alu_src_b, exp_mem_read, exp_mem_write, exp_result_src, exp_pc_src);
            $display("       Actual   -> RegWrite:%b, ALUOp:%-8s, ALUSrcB:%b, MemR:%b, MemW:%b, ResSrc:%b, PCSrc:%b",
                     reg_write, alu_op.name(), alu_src_b, mem_read, mem_write, result_src, pc_src);
            fail_count++;
        end
    endtask

    // -------------------------------------------------------------------------
    // Stimulus
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("ares_control_unit_tb.vcd");
        $dumpvars(0, ares_control_unit_tb);

        $display("==================================================================");
        $display("       ARES-32: Starting Control Unit & Decoder Unit Tests        ");
        $display("==================================================================");

        // 1. R-Type ADD (opcode 0110011, funct3 000, funct7_b5 0)
        opcode = OPCODE_R_TYPE; funct3 = 3'b000; funct7_b5 = 1'b0;
        rs1_data = 32'd0; rs2_data = 32'd0;
        check_ctrl("R-Type: ADD", 1'b1, ALU_ADD, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 2. R-Type SUB (opcode 0110011, funct3 000, funct7_b5 1)
        funct7_b5 = 1'b1;
        check_ctrl("R-Type: SUB", 1'b1, ALU_SUB, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 3. R-Type SRA (opcode 0110011, funct3 101, funct7_b5 1)
        funct3 = 3'b101; funct7_b5 = 1'b1;
        check_ctrl("R-Type: SRA", 1'b1, ALU_SRA, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 4. I-Type ADDI (opcode 0010011, funct3 000)
        opcode = OPCODE_I_IMM; funct3 = 3'b000; funct7_b5 = 1'b0;
        check_ctrl("I-Type: ADDI", 1'b1, ALU_ADD, ALU_SRC_B_IMM, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 5. Load Word LW (opcode 0000011, funct3 010)
        opcode = OPCODE_LOAD; funct3 = 3'b010;
        check_ctrl("Load: LW", 1'b1, ALU_ADD, ALU_SRC_B_IMM, 1'b1, 1'b0, RESULT_MEM, 1'b0);

        // 6. Store Word SW (opcode 0100011, funct3 010)
        opcode = OPCODE_STORE; funct3 = 3'b010;
        check_ctrl("Store: SW", 1'b0, ALU_ADD, ALU_SRC_B_IMM, 1'b0, 1'b1, RESULT_ALU, 1'b0);

        // 7. Branch BEQ TAKEN (opcode 1100011, funct3 000, rs1 == rs2)
        opcode = OPCODE_BRANCH; funct3 = 3'b000;
        rs1_data = 32'h12345678; rs2_data = 32'h12345678;
        check_ctrl("Branch: BEQ (Taken)", 1'b0, ALU_SUB, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b1);

        // 8. Branch BEQ NOT TAKEN (opcode 1100011, funct3 000, rs1 != rs2)
        rs2_data = 32'h99999999;
        check_ctrl("Branch: BEQ (Not Taken)", 1'b0, ALU_SUB, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 9. Branch BLT TAKEN Signed (rs1 = -5, rs2 = +5)
        funct3 = 3'b100;
        rs1_data = -32'd5; rs2_data = 32'd5;
        check_ctrl("Branch: BLT (Signed Taken)", 1'b0, ALU_SUB, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_ALU, 1'b1);

        // 10. Jump JAL (opcode 1101111)
        opcode = OPCODE_JAL;
        check_ctrl("Jump: JAL", 1'b1, ALU_ADD, ALU_SRC_B_RS2, 1'b0, 1'b0, RESULT_PC4, 1'b1);

        // 11. Upper Immediate LUI (opcode 0110111)
        opcode = OPCODE_LUI;
        check_ctrl("Upper Imm: LUI", 1'b1, ALU_ADD, ALU_SRC_B_IMM, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // 12. Upper Immediate AUIPC (opcode 0010111)
        opcode = OPCODE_AUIPC;
        check_ctrl("Upper Imm: AUIPC", 1'b1, ALU_ADD, ALU_SRC_B_IMM, 1'b0, 1'b0, RESULT_ALU, 1'b0);

        // ---------------------------------------------------------------------
        // Summary
        // ---------------------------------------------------------------------
        #10;
        $display("==================================================================");
        $display("       TEST SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("==================================================================");

        if (fail_count == 0) begin
            $display(">> SUCCESS: ALL CONTROL UNIT TESTS PASSED SPECIFICATION! <<");
        end else begin
            $display(">> ERROR: SOME CONTROL UNIT TESTS FAILED! <<");
        end

        $finish;
    end

endmodule : ares_control_unit_tb
