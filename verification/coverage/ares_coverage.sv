// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_coverage.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Functional Coverage Model for ARES-32 Processor Verification
//              Contains covergroups for Opcode distribution, ALU operations,
//              Hazard forwarding cross-coverage, stall cycles, and branch directions.
// ==============================================================================

`timescale 1ns / 1ps

module ares_coverage
    import ares_pkg::*;
(
    input logic        clk,
    input logic        rst_n,

    // Instruction Sampling
    input logic [6:0]  opcode,
    input logic [2:0]  funct3,
    input alu_op_e     alu_op,

    // Hazard Sampling
    input logic [1:0]  forward_a,
    input logic [1:0]  forward_b,
    input logic        stall_pc,
    input logic        flush_id_ex,

    // Branch & Memory Sampling
    input logic        branch_taken,
    input logic [1:0]  byte_offset,
    input logic        mem_write,
    input logic        mem_read
);

    // -------------------------------------------------------------------------
    // Covergroup 1: Instruction Opcodes & ALU Operations
    // -------------------------------------------------------------------------
    covergroup cg_instructions @(posedge clk);
        option.per_instance = 1;
        option.name = "ARES32_Instruction_Coverage";

        cp_opcode: coverpoint opcode {
            bins r_type  = {OPCODE_R_TYPE};
            bins i_imm   = {OPCODE_I_IMM};
            bins load    = {OPCODE_LOAD};
            bins store   = {OPCODE_STORE};
            bins branch  = {OPCODE_BRANCH};
            bins jal     = {OPCODE_JAL};
            bins jalr    = {OPCODE_JALR};
            bins lui     = {OPCODE_LUI};
            bins auipc   = {OPCODE_AUIPC};
            bins system  = {OPCODE_SYSTEM};
        }

        cp_alu_op: coverpoint alu_op {
            bins add_op  = {ALU_ADD};
            bins sub_op  = {ALU_SUB};
            bins sll_op  = {ALU_SLL};
            bins slt_op  = {ALU_SLT};
            bins sltu_op = {ALU_SLTU};
            bins xor_op  = {ALU_XOR};
            bins srl_op  = {ALU_SRL};
            bins sra_op  = {ALU_SRA};
            bins or_op   = {ALU_OR};
            bins and_op  = {ALU_AND};
        }
    endgroup

    // -------------------------------------------------------------------------
    // Covergroup 2: Pipeline Hazard & Forwarding Scenarios
    // -------------------------------------------------------------------------
    covergroup cg_hazards @(posedge clk);
        option.per_instance = 1;
        option.name = "ARES32_Hazard_Coverage";

        cp_forward_a: coverpoint forward_a {
            bins none     = {2'b00};
            bins mem_wb   = {2'b01};
            bins ex_mem   = {2'b10};
        }

        cp_forward_b: coverpoint forward_b {
            bins none     = {2'b00};
            bins mem_wb   = {2'b01};
            bins ex_mem   = {2'b10};
        }

        cross_forwarding: cross cp_forward_a, cp_forward_b;

        cp_stall: coverpoint stall_pc {
            bins no_stall = {1'b0};
            bins stall    = {1'b1};
        }

        cp_flush: coverpoint flush_id_ex {
            bins no_flush = {1'b0};
            bins flush    = {1'b1};
        }
    endgroup

    // -------------------------------------------------------------------------
    // Covergroup 3: Branch & Memory Alignment Coverage
    // -------------------------------------------------------------------------
    covergroup cg_branches_and_memory @(posedge clk);
        option.per_instance = 1;
        option.name = "ARES32_Branch_Mem_Coverage";

        cp_branch: coverpoint branch_taken {
            bins not_taken = {1'b0};
            bins taken     = {1'b1};
        }

        cp_byte_offset: coverpoint byte_offset {
            bins b0 = {2'b00};
            bins b1 = {2'b01};
            bins b2 = {2'b10};
            bins b3 = {2'b11};
        }
    endgroup

    // Instantiate Covergroups
    cg_instructions          cov_inst   = new();
    cg_hazards               cov_hazard = new();
    cg_branches_and_memory   cov_branch_mem = new();

endmodule : ares_coverage
