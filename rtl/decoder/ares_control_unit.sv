// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_control_unit.sv
// Description: Synthesizable Main Control Unit, ALU Decoder, and Branch Evaluator
// =============================================================================

`timescale 1ns / 1ps

module ares_control_unit
    import ares_pkg::*;
(
    // Instruction Fields
    input  logic [6:0]       opcode,          // inst[6:0]
    input  logic [2:0]       funct3,          // inst[14:12]
    input  logic             funct7_b5,       // inst[30]

    // Operand Comparison (for Branch Resolution in Decode)
    input  logic [XLEN-1:0]  rs1_data,        // Source 1 value for branch comparison
    input  logic [XLEN-1:0]  rs2_data,        // Source 2 value for branch comparison

    // Datapath Control Outputs
    output logic             reg_write,       // Register file write-enable
    output imm_src_e         imm_src,         // Immediate format selector
    output alu_src_a_e       alu_src_a,       // Operand A selector (RS1 vs PC)
    output alu_src_b_e       alu_src_b,       // Operand B selector (RS2 vs IMM)
    output alu_op_e          alu_op,          // 4-bit ALU operation code
    output logic             mem_read,        // Data memory read-enable
    output logic             mem_write,       // Data memory write-enable
    output result_src_e      result_src,      // Writeback multiplexer selector
    output logic             pc_src,          // Next-PC selector (0: PC+4, 1: Branch/Jump Target)
    output logic             jalr,            // JALR target selector (target = rs1 + imm)
    output logic             is_illegal_inst  // High if instruction is invalid/unimplemented
);

    // -------------------------------------------------------------------------
    // Internal Control Signals
    // -------------------------------------------------------------------------
    logic branch;
    logic jump;
    logic branch_condition_met;

    // -------------------------------------------------------------------------
    // Sub-Block 1: Main Opcode Decoder
    // -------------------------------------------------------------------------
    always_comb begin
        // Safe default values (prevent latch inference)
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
            // -----------------------------------------------------------------
            // R-Type: Register-Register Arithmetic
            // -----------------------------------------------------------------
            OPCODE_R_TYPE: begin
                reg_write = 1'b1;
                alu_src_a = ALU_SRC_A_RS1;
                alu_src_b = ALU_SRC_B_RS2;
                result_src = RESULT_ALU;
            end

            // -----------------------------------------------------------------
            // I-Type: Immediate Arithmetic (ADDI, SLTI, ANDI, etc.)
            // -----------------------------------------------------------------
            OPCODE_I_IMM: begin
                reg_write = 1'b1;
                imm_src   = IMM_I;
                alu_src_a = ALU_SRC_A_RS1;
                alu_src_b = ALU_SRC_B_IMM;
                result_src = RESULT_ALU;
            end

            // -----------------------------------------------------------------
            // Load Instructions (LW, LH, LB, LHU, LBU)
            // -----------------------------------------------------------------
            OPCODE_LOAD: begin
                reg_write = 1'b1;
                imm_src   = IMM_I;
                alu_src_a = ALU_SRC_A_RS1;
                alu_src_b = ALU_SRC_B_IMM;
                mem_read  = 1'b1;
                result_src = RESULT_MEM;
            end

            // -----------------------------------------------------------------
            // Store Instructions (SW, SH, SB)
            // -----------------------------------------------------------------
            OPCODE_STORE: begin
                imm_src   = IMM_S;
                alu_src_a = ALU_SRC_A_RS1;
                alu_src_b = ALU_SRC_B_IMM;
                mem_write = 1'b1;
            end

            // -----------------------------------------------------------------
            // Branch Instructions (BEQ, BNE, BLT, BGE, BLTU, BGEU)
            // -----------------------------------------------------------------
            OPCODE_BRANCH: begin
                imm_src   = IMM_B;
                alu_src_a = ALU_SRC_A_RS1;
                alu_src_b = ALU_SRC_B_RS2;
                branch    = 1'b1;
            end

            // -----------------------------------------------------------------
            // Jump and Link (JAL)
            // -----------------------------------------------------------------
            OPCODE_JAL: begin
                reg_write = 1'b1;
                imm_src   = IMM_J;
                jump      = 1'b1;
                result_src = RESULT_PC4; // Return address (PC+4) written to rd
            end

            // -----------------------------------------------------------------
            // Jump and Link Register (JALR)
            // -----------------------------------------------------------------
            OPCODE_JALR: begin
                reg_write = 1'b1;
                imm_src   = IMM_I;
                jump      = 1'b1;
                jalr      = 1'b1;
                result_src = RESULT_PC4; // Return address (PC+4) written to rd
            end

            // -----------------------------------------------------------------
            // Load Upper Immediate (LUI)
            // -----------------------------------------------------------------
            OPCODE_LUI: begin
                reg_write = 1'b1;
                imm_src   = IMM_U;
                alu_src_a = ALU_SRC_A_RS1; // We feed zero into rs1 port or ALU pass
                alu_src_b = ALU_SRC_B_IMM;
                result_src = RESULT_ALU;
            end

            // -----------------------------------------------------------------
            // Add Upper Immediate to PC (AUIPC)
            // -----------------------------------------------------------------
            OPCODE_AUIPC: begin
                reg_write = 1'b1;
                imm_src   = IMM_U;
                alu_src_a = ALU_SRC_A_PC;  // Operand A is PC
                alu_src_b = ALU_SRC_B_IMM; // Operand B is imm_ext
                result_src = RESULT_ALU;
            end

            default: begin
                is_illegal_inst = 1'b1;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Sub-Block 2: ALU Operation Decoder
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

            // Memory Operations, AUIPC, and JALR all execute an address ADD
            OPCODE_LOAD,
            OPCODE_STORE,
            OPCODE_AUIPC,
            OPCODE_JALR: begin
                alu_op = ALU_ADD;
            end

            // LUI directly passes the immediate through the ALU (0 + imm)
            OPCODE_LUI: begin
                alu_op = ALU_ADD;
            end

            // Branch Instructions: ALU subtracts to evaluate conditions
            OPCODE_BRANCH: begin
                alu_op = ALU_SUB;
            end

            default: begin
                alu_op = ALU_ADD;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Sub-Block 3: Branch Condition Evaluator (ID Stage)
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

    // PC Redirection signal: Active if unconditional jump OR taken conditional branch
    assign pc_src = (branch && branch_condition_met) || jump;

endmodule : ares_control_unit
