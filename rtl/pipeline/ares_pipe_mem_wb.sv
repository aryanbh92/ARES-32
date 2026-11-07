// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipe_mem_wb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: MEM/WB Inter-Stage Pipeline Register (Memory Access to Writeback)
//              Latching synchronous SRAM read words and ALU outputs for register commit
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipe_mem_wb
    import ares_pkg::*;
(
    input  logic             clk,
    input  logic             rst_n,

    // Control Inputs (from MEM)
    input  logic             mem_reg_write,
    input  result_src_e      mem_result_src,

    // Data Inputs (from MEM)
    input  logic [XLEN-1:0]  mem_alu_result,
    input  logic [XLEN-1:0]  mem_read_data,
    input  logic [4:0]       mem_rd_addr,
    input  logic [XLEN-1:0]  mem_pc_plus_4,

    // Control Outputs (to WB)
    output logic             wb_reg_write,
    output result_src_e      wb_result_src,

    // Data Outputs (to WB)
    output logic [XLEN-1:0]  wb_alu_result,
    output logic [XLEN-1:0]  wb_read_data,
    output logic [4:0]       wb_rd_addr,
    output logic [XLEN-1:0]  wb_pc_plus_4
);

    // -------------------------------------------------------------------------
    // Synchronous Pipeline Flop Array
    // Design Note: Isolates memory SRAM access timing paths from the register 
    // file write ports. `wb_alu_result` and `wb_read_data` are multiplexed in 
    // the WB stage before feeding the writeback port of `ares_regfile` as well 
    // as MEM-to-EX forwarding networks.
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wb_reg_write   <= 1'b0;
            wb_result_src  <= RESULT_ALU;
            wb_alu_result  <= 32'd0;
            wb_read_data   <= 32'd0;
            wb_rd_addr     <= 5'd0;
            wb_pc_plus_4   <= 32'd0;
        end else begin
            wb_reg_write   <= mem_reg_write;
            wb_result_src  <= mem_result_src;
            wb_alu_result  <= mem_alu_result;
            wb_read_data   <= mem_read_data;
            wb_rd_addr     <= mem_rd_addr;
            wb_pc_plus_4   <= mem_pc_plus_4;
        end
    end

endmodule : ares_pipe_mem_wb
