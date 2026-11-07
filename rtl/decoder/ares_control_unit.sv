// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_control_unit.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable Control Unit, ALU Decoder & Branch Evaluator
//              Implements two-level hierarchical decoding for shallow logic depth
// ==============================================================================

`timescale 1ns / 1ps

module ares_control_unit
    import ares_pkg::*;
(
    // Instruction Bitfields
    input  logic [6:0]       opcode,          // inst[6:0]
    input  logic [2:0]       funct3,          // inst[14:12]
    input  logic             funct7_b5,       // inst[30] (Differentiates ADD/SUB, SRL/SRA)

    // Operand Buses (Used for early branch resolution in Decode)
    input  logic [XLEN-1:0]  rs1_data,        // Source register 1 value
    input  logic [XLEN-1:0]  rs2_data,        // Source register 2 value

    // Datapath Routing & Write Enables
    output logic             reg_write,       // Register file write-enable
    output imm_src_e         imm_src,         // Immediate format selector (I, S, B, U, J)
    output alu_src_a_e       alu_src_a,       // ALU Operand A selector (RS1 vs PC)
    output alu_src_b_e       alu_src_b,       // ALU Operand B selector (RS2 vs Immediate)
    output alu_op_e          alu_op,          // Decoded 4-bit ALU operation
    output logic             mem_read,        // Data memory read strobe
    output logic             mem_write,       // Data memory write strobe
    output result_src_e      result_src,      // Writeback MUX select (ALU, MEM, PC+4)
    output logic             pc_src,          // Next-PC select (0: PC+4, 1: Branch/Jump Target)
    output logic             jalr,            // JALR target select (target = (rs1 + imm) & ~1)
    output logic             is_illegal_inst  // Flag asserted on unrecognized opcode
);

    logic branch;
    logic jump;
    logic branch_condition_met;

    // -------------------------------------------------------------------------
    // Level 1: Main Opcode Decoder
    // Evaluates the primary 7-bit opcode to establish general datapath steering.
    // -------------------------------------------------------------------------
    always_comb begin
        // Safe default assignments to guarantee no unintended latch inference
        reg_write       = 1'b0;
        imm_src         = IMM_I;
        alu_src_a       = ALU_SRC_A_RS1;
        alu_src_b       = ALU_SRC_B_RS2;
        mem_read        = 1'b0;
        mem_write       = 1'b0;
        result_src      = RESULT_ALU;
        branch          = 1'b0;
        jump            = 1'b0;
        jalr            = 1'b0;
        is_illegal_inst = 1'b0;

        case (opcode)
            // R-Type: Register-Register arithmetic (ADD, SUB, AND, OR, SLL, etc.)
            OPCODE_R_TYPE: begin
                reg_write  = 1'b1;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_RS2;
                result_src = RESULT_ALU;
            end

            // I-Type: Immediate arithmetic (ADDI, SLTI, ANDI, etc.)
            OPCODE_I_IMM: begin
                reg_write  = 1'b1;
                imm_src    = IMM_I;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_IMM;
                result_src = RESULT_ALU;
            end

            // Load: Memory read (LW, LH, LB, LHU, LBU)
            OPCODE_LOAD: begin
                reg_write  = 1'b1;
                imm_src    = IMM_I;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_IMM;
                mem_read   = 1'b1;
                result_src = RESULT_MEM;
            end

            // Store: Memory write (SW, SH, SB)
            OPCODE_STORE: begin
                imm_src    = IMM_S;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_IMM;
                mem_write  = 1'b1;
            end

            // Branch: Conditional jumps (BEQ, BNE, BLT, BGE, BLTU, BGEU)
            OPCODE_BRANCH: begin
                imm_src    = IMM_B;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_RS2;
                branch     = 1'b1;
            end

            // JAL: Unconditional Jump and Link
            OPCODE_JAL: begin
                reg_write  = 1'b1;
                imm_src    = IMM_J;
                jump       = 1'b1;
                result_src = RESULT_PC4; // Return address (PC+4) written to rd
            end

            // JALR: Register-Indirect Jump and Link
            OPCODE_JALR: begin
                reg_write  = 1'b1;
                imm_src    = IMM_I;
                jump       = 1'b1;
                jalr       = 1'b1;
                result_src = RESULT_PC4;
            end

            // LUI: Load Upper Immediate
            OPCODE_LUI: begin
                reg_write  = 1'b1;
                imm_src    = IMM_U;
                alu_src_a  = ALU_SRC_A_RS1;
                alu_src_b  = ALU_SRC_B_IMM;
                result_src = RESULT_ALU;
            end

            // AUIPC: Add Upper Immediate to PC
            OPCODE_AUIPC: begin
                reg_write  = 1'b1;
                imm_src    = IMM_U;
                alu_src_a  = ALU_SRC_A_PC;  // Operand A routed from PC
                alu_src_b  = ALU_SRC_B_IMM;
                result_src = RESULT_ALU;
            end

            default: begin
                is_illegal_inst = 1'b1;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Level 2: ALU Operation Decoder
    // Evaluates funct3 and bit 30 (funct7_b5) to establish the exact ALU operation.
    // -------------------------------------------------------------------------
    always_comb begin
        case (opcode)
            // R-Type Instructions
            OPCODE_R_TYPE: begin
                case (funct3)
                    3'b000:  alu_op = (funct7_b5) ? ALU_SUB : ALU_ADD;
                    3'b001:  alu_op = ALU_SLL;
                    3'b010:  alu_op = ALU_SLT;
                    3'b011:  alu_op = ALU_SLTU;
                    3'b100:  alu_op = ALU_XOR;
                    3'b101:  alu_op = (funct7_b5) ? ALU_SRA : ALU_SRL;
                    3'b110:  alu_op = ALU_OR;
                    3'b111:  alu_op = ALU_AND;
                    default: alu_op = ALU_ADD;
                endcase
            end

            // I-Type Immediate Arithmetic
            // Note: Only SRAI / SRLI use funct7_b5. ADDI ignores bit 30.
            OPCODE_I_IMM: begin
                case (funct3)
                    3'b000:  alu_op = ALU_ADD; // ADDI
                    3'b001:  alu_op = ALU_SLL; // SLLI
                    3'b010:  alu_op = ALU_SLT; // SLTI
                    3'b011:  alu_op = ALU_SLTU;// SLTIU
                    3'b100:  alu_op = ALU_XOR; // XORI
                    3'b101:  alu_op = (funct7_b5) ? ALU_SRA : ALU_SRL; // SRAI / SRLI
                    3'b110:  alu_op = ALU_OR;  // ORI
                    3'b111:  alu_op = ALU_AND; // ANDI
                    default: alu_op = ALU_ADD;
                endcase
            end

            // Memory address generation (base + offset)
            OPCODE_LOAD,
            OPCODE_STORE,
            OPCODE_AUIPC,
            OPCODE_JALR,
            OPCODE_LUI: begin
                alu_op = ALU_ADD;
            end

            // Branch Instructions: subtract to compare operands
            OPCODE_BRANCH: begin
                alu_op = ALU_SUB;
            end

            default: begin
                alu_op = ALU_ADD;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Branch Condition Evaluation
    // -------------------------------------------------------------------------
    always_comb begin
        case (funct3)
            3'b000:  branch_condition_met = (rs1_data == rs2_data);                  // BEQ
            3'b001:  branch_condition_met = (rs1_data != rs2_data);                  // BNE
            3'b100:  branch_condition_met = ($signed(rs1_data) < $signed(rs2_data)); // BLT
            3'b101:  branch_condition_met = ($signed(rs1_data) >= $signed(rs2_data));// BGE
            3'b110:  branch_condition_met = (rs1_data < rs2_data);                  // BLTU
            3'b111:  branch_condition_met = (rs1_data >= rs2_data);                 // BGEU
            default: branch_condition_met = 1'b0;
        endcase
    end

    assign pc_src = (branch && branch_condition_met) || jump;

endmodule : ares_control_unit
