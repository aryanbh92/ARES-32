// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipe_id_ex.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: ID/EX Inter-Stage Pipeline Register (Decode to Execute)
//              Propagates decoded control words, immediate constants, and operand specs
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipe_id_ex
    import ares_pkg::*;
(
    input  logic             clk,
    input  logic             rst_n,
    input  logic             flush,       // Active-high flush: inserts a bubble

    // Control Inputs (from ID)
    input  logic             id_reg_write,
    input  result_src_e      id_result_src,
    input  logic             id_mem_write,
    input  logic             id_mem_read,
    input  alu_op_e          id_alu_op,
    input  alu_src_a_e       id_alu_src_a,
    input  alu_src_b_e       id_alu_src_b,
    input  logic             id_branch,
    input  logic             id_jump,
    input  logic             id_jalr,

    // Data Inputs (from ID)
    input  logic [XLEN-1:0]  id_pc,
    input  logic [XLEN-1:0]  id_rs1_data,
    input  logic [XLEN-1:0]  id_rs2_data,
    input  logic [XLEN-1:0]  id_imm_ext,
    input  logic [4:0]       id_rs1_addr,
    input  logic [4:0]       id_rs2_addr,
    input  logic [4:0]       id_rd_addr,
    input  logic [2:0]       id_funct3,

    // Control Outputs (to EX)
    output logic             ex_reg_write,
    output result_src_e      ex_result_src,
    output logic             ex_mem_write,
    output logic             ex_mem_read,
    output alu_op_e          ex_alu_op,
    output alu_src_a_e       ex_alu_src_a,
    output alu_src_b_e       ex_alu_src_b,
    output logic             ex_branch,
    output logic             ex_jump,
    output logic             ex_jalr,

    // Data Outputs (to EX)
    output logic [XLEN-1:0]  ex_pc,
    output logic [XLEN-1:0]  ex_rs1_data,
    output logic [XLEN-1:0]  ex_rs2_data,
    output logic [XLEN-1:0]  ex_imm_ext,
    output logic [4:0]       ex_rs1_addr,
    output logic [4:0]       ex_rs2_addr,
    output logic [4:0]       ex_rd_addr,
    output logic [2:0]       ex_funct3
);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            ex_reg_write  <= 1'b0;
            ex_result_src <= RESULT_ALU;
            ex_mem_write  <= 1'b0;
            ex_mem_read   <= 1'b0;
            ex_alu_op     <= ALU_ADD;
            ex_alu_src_a  <= ALU_SRC_A_RS1;
            ex_alu_src_b  <= ALU_SRC_B_RS2;
            ex_branch     <= 1'b0;
            ex_jump       <= 1'b0;
            ex_jalr       <= 1'b0;

            ex_pc         <= 32'd0;
            ex_rs1_data   <= 32'd0;
            ex_rs2_data   <= 32'd0;
            ex_imm_ext    <= 32'd0;
            ex_rs1_addr   <= 5'd0;
            ex_rs2_addr   <= 5'd0;
            ex_rd_addr    <= 5'd0;
            ex_funct3     <= 3'd0;
        end else begin
            ex_reg_write  <= id_reg_write;
            ex_result_src <= id_result_src;
            ex_mem_write  <= id_mem_write;
            ex_mem_read   <= id_mem_read;
            ex_alu_op     <= id_alu_op;
            ex_alu_src_a  <= id_alu_src_a;
            ex_alu_src_b  <= id_alu_src_b;
            ex_branch     <= id_branch;
            ex_jump       <= id_jump;
            ex_jalr       <= id_jalr;

            ex_pc         <= id_pc;
            ex_rs1_data   <= id_rs1_data;
            ex_rs2_data   <= id_rs2_data;
            ex_imm_ext    <= id_imm_ext;
            ex_rs1_addr   <= id_rs1_addr;
            ex_rs2_addr   <= id_rs2_addr;
            ex_rd_addr    <= id_rd_addr;
            ex_funct3     <= id_funct3;
        end
    end

endmodule : ares_pipe_id_ex
