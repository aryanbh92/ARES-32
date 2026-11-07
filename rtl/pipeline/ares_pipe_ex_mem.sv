// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipe_ex_mem.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: EX/MEM Inter-Stage Pipeline Register (Execute to Memory Access)
//              Samples ALU execution results, store payloads, and writeback metadata
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipe_ex_mem
    import ares_pkg::*;
(
    input  logic             clk,
    input  logic             rst_n,

    // Control Inputs (from EX)
    input  logic             ex_reg_write,
    input  result_src_e      ex_result_src,
    input  logic             ex_mem_write,
    input  logic             ex_mem_read,

    // Data Inputs (from EX)
    input  logic [XLEN-1:0]  ex_alu_result,
    input  logic [XLEN-1:0]  ex_write_data,
    input  logic [4:0]       ex_rd_addr,
    input  logic [XLEN-1:0]  ex_pc_plus_4,
    input  logic [2:0]       ex_funct3,

    // Control Outputs (to MEM)
    output logic             mem_reg_write,
    output result_src_e      mem_result_src,
    output logic             mem_mem_write,
    output logic             mem_mem_read,

    // Data Outputs (to MEM)
    output logic [XLEN-1:0]  mem_alu_result,
    output logic [XLEN-1:0]  mem_write_data,
    output logic [4:0]       mem_rd_addr,
    output logic [XLEN-1:0]  mem_pc_plus_4,
    output logic [2:0]       mem_funct3
);

    // -------------------------------------------------------------------------
    // Synchronous Pipeline Flop Array
    // Design Note: EX/MEM boundary does not require synchronous flushing under 
    // basic branch resolution because branches resolve at the end of EX, 
    // simultaneously flushing IF/ID and ID/EX while allowing previous EX results 
    // to complete cleanly.
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Clear all control strobes to prevent spurious memory operations
            mem_reg_write  <= 1'b0;
            mem_result_src <= RESULT_ALU;
            mem_mem_write  <= 1'b0;
            mem_mem_read   <= 1'b0;

            // Zero datapaths on reset
            mem_alu_result <= 32'd0;
            mem_write_data <= 32'd0;
            mem_rd_addr    <= 5'd0;
            mem_pc_plus_4  <= 32'd0;
            mem_funct3     <= 3'd0;
        end else begin
            // Propagate control signals
            mem_reg_write  <= ex_reg_write;
            mem_result_src <= ex_result_src;
            mem_mem_write  <= ex_mem_write;
            mem_mem_read   <= ex_mem_read;

            // Propagate calculated address / ALU result and store operand
            mem_alu_result <= ex_alu_result;
            mem_write_data <= ex_write_data;
            mem_rd_addr    <= ex_rd_addr;
            mem_pc_plus_4  <= ex_pc_plus_4;
            mem_funct3     <= ex_funct3;
        end
    end

endmodule : ares_pipe_ex_mem
