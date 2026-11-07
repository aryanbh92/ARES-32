// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_single_cycle_top.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Top-Level Synthesizable RV32I Single-Cycle Processor Core
//              Executes one instruction per clock period (CPI = 1.0)
//              Serves as the architectural baseline for pipelined speedup comparisons
// ==============================================================================

`timescale 1ns / 1ps

module ares_single_cycle_top
    import ares_pkg::*;
#(
    parameter string IMEM_INIT_FILE = "",
    parameter string DMEM_INIT_FILE = "",
    parameter int    MEM_DEPTH      = 1024
)(
    input  logic             clk,             // Master clock
    input  logic             rst_n,           // Asynchronous active-low reset

    // Diagnostic & Verification Outputs
    output logic [XLEN-1:0]  dbg_pc,          // Current Program Counter
    output logic [XLEN-1:0]  dbg_instruction, // Current Instruction word
    output logic             dbg_reg_write,   // Register File write enable
    output logic [4:0]       dbg_rd_addr,     // Destination register address
    output logic [XLEN-1:0]  dbg_rd_data,     // Data written to destination register
    output logic [XLEN-1:0]  dbg_alu_result,  // ALU output
    output logic             dbg_mem_write    // Data Memory write enable
);

    // -------------------------------------------------------------------------
    // Datapath Internal Nets
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] pc;
    logic [XLEN-1:0] next_pc;
    logic [XLEN-1:0] pc_plus_4;
    logic [XLEN-1:0] target_pc;
    logic [XLEN-1:0] instruction;

    // Decoded bitfields
    logic [6:0]      opcode;
    logic [4:0]      rd;
    logic [2:0]      funct3;
    logic [4:0]      rs1;
    logic [4:0]      rs2;
    logic            funct7_b5;

    assign opcode    = instruction[6:0];
    assign rd        = instruction[11:7];
    assign funct3    = instruction[14:12];
    assign rs1       = instruction[19:15];
    assign rs2       = instruction[24:20];
    assign funct7_b5 = instruction[30];

    // Control signals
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

    // Register File & Immediate Nets
    logic [XLEN-1:0] rs1_data;
    logic [XLEN-1:0] rs2_data;
    logic [XLEN-1:0] imm_ext;

    // ALU Nets
    logic [XLEN-1:0] alu_in_a;
    logic [XLEN-1:0] alu_in_b;
    logic [XLEN-1:0] alu_result;
    logic            zero;

    // Memory & Writeback Nets
    logic [XLEN-1:0] mem_read_data;
    logic [XLEN-1:0] result;

    // -------------------------------------------------------------------------
    // 1. Program Counter & Next PC Logic
    // -------------------------------------------------------------------------
    ares_pc #(
        .RESET_VECTOR(32'h00000000)
    ) u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_en   (1'b1), // Always enabled in single-cycle mode
        .next_pc (next_pc),
        .pc      (pc)
    );

    // Sequential PC ($PC + 4)
    assign pc_plus_4 = pc + 32'd4;

    // Target PC calculation (JALR vs Branches/JAL)
    always_comb begin
        if (jalr) begin
            // JALR: Target is (rs1 + imm) & ~1 (forces LSB to 0)
            target_pc = (rs1_data + imm_ext) & ~32'd1;
        end else begin
            // JAL and Branches: Target is (PC + imm)
            target_pc = pc + imm_ext;
        end
    end

    // Next PC Selection
    assign next_pc = (pc_src) ? target_pc : pc_plus_4;

    // -------------------------------------------------------------------------
    // 2. Instruction Memory
    // -------------------------------------------------------------------------
    ares_imem #(
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(IMEM_INIT_FILE)
    ) u_imem (
        .addr        (pc),
        .instruction (instruction)
    );

    // -------------------------------------------------------------------------
    // 3. Control Unit
    // -------------------------------------------------------------------------
    ares_control_unit u_control (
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
    // 4. Register File & Immediate Generator
    // -------------------------------------------------------------------------
    ares_regfile #(
        .ENABLE_INTERNAL_FORWARDING(1'b0) // Not required for single-cycle
    ) u_regfile (
        .clk          (clk),
        .rst_n        (rst_n),
        .rs1_addr     (rs1),
        .rs1_data     (rs1_data),
        .rs2_addr     (rs2),
        .rs2_data     (rs2_data),
        .reg_write_en (reg_write),
        .rd_addr      (rd),
        .rd_data      (result)
    );

    ares_imm_gen u_imm_gen (
        .instruction (instruction),
        .imm_src     (imm_src),
        .imm_ext     (imm_ext)
    );

    // -------------------------------------------------------------------------
    // 5. Arithmetic Logic Unit (ALU)
    // -------------------------------------------------------------------------
    // ALU Input Multiplexers
    assign alu_in_a = (alu_src_a == ALU_SRC_A_PC)  ? pc      : rs1_data;
    assign alu_in_b = (alu_src_b == ALU_SRC_B_IMM) ? imm_ext : rs2_data;

    ares_alu u_alu (
        .operand_a  (alu_in_a),
        .operand_b  (alu_in_b),
        .alu_op     (alu_op),
        .alu_result (alu_result),
        .zero       (zero)
    );

    // -------------------------------------------------------------------------
    // 6. Data Memory
    // -------------------------------------------------------------------------
    ares_dmem #(
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(DMEM_INIT_FILE)
    ) u_dmem (
        .clk        (clk),
        .rst_n      (rst_n),
        .mem_read   (mem_read),
        .mem_write  (mem_write),
        .funct3     (funct3),
        .addr       (alu_result),
        .write_data (rs2_data),
        .read_data  (mem_read_data)
    );

    // -------------------------------------------------------------------------
    // 7. Writeback Multiplexer
    // -------------------------------------------------------------------------
    always_comb begin
        case (result_src)
            RESULT_MEM: result = mem_read_data;
            RESULT_PC4: result = pc_plus_4;
            default:    result = alu_result;
        endcase
    end

    // -------------------------------------------------------------------------
    // Diagnostic Output Assignments
    // -------------------------------------------------------------------------
    assign dbg_pc          = pc;
    assign dbg_instruction = instruction;
    assign dbg_reg_write   = reg_write;
    assign dbg_rd_addr     = rd;
    assign dbg_rd_data     = result;
    assign dbg_alu_result  = alu_result;
    assign dbg_mem_write   = mem_write;

endmodule : ares_single_cycle_top
