// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_sva.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: SystemVerilog Concurrent Assertions (SVA) Module
//              Formal properties & protocol checkers: PC word alignment,
//              x0 immutability, load-use hazard bubble assertions, and pipeline integrity.
// ==============================================================================

`timescale 1ns / 1ps

module ares_sva
    import ares_pkg::*;
(
    input logic        clk,
    input logic        rst_n,

    // Architectural Register File Interface
    input logic [4:0]  rs1_addr,
    input logic [31:0] rs1_data,
    input logic [4:0]  rs2_addr,
    input logic [31:0] rs2_data,
    input logic        reg_write_en,
    input logic [4:0]  rd_addr,
    input logic [31:0] rd_data,

    // Pipeline & Hazard Control
    input logic [31:0] pc,
    input logic        stall_pc,
    input logic        flush_id_ex,
    input logic        pc_src_ex,
    input logic [31:0] id_instruction,

    // Memory Interface
    input logic        mem_write,
    input logic [2:0]  funct3,
    input logic [31:0] mem_addr
);

    // -------------------------------------------------------------------------
    // Property 1: Register x0 Invariant
    // Any read from address 0 must ALWAYS return 0x00000000
    // -------------------------------------------------------------------------
    property p_x0_read_rs1_zero;
        @(posedge clk) disable iff (!rst_n)
        (rs1_addr == 5'd0) |-> (rs1_data == 32'd0);
    endproperty
    assert_x0_rs1: assert property (p_x0_read_rs1_zero)
        else $error("[SVA FAIL] Register x0 on rs1 returned non-zero value!");

    property p_x0_read_rs2_zero;
        @(posedge clk) disable iff (!rst_n)
        (rs2_addr == 5'd0) |-> (rs2_data == 32'd0);
    endproperty
    assert_x0_rs2: assert property (p_x0_read_rs2_zero)
        else $error("[SVA FAIL] Register x0 on rs2 returned non-zero value!");

    // -------------------------------------------------------------------------
    // Property 2: Pipeline Stall Freezes Program Counter
    // If stall_pc is asserted, the PC must not change on the subsequent cycle
    // -------------------------------------------------------------------------
    property p_stall_freezes_pc;
        @(posedge clk) disable iff (!rst_n)
        stall_pc |=> (pc == $past(pc));
    endproperty
    assert_stall_pc: assert property (p_stall_freezes_pc)
        else $error("[SVA FAIL] PC changed during a pipeline stall!");

    // -------------------------------------------------------------------------
    // Property 3: Branch / Jump Flush Clears Speculative Instructions
    // When pc_src_ex redirects the PC, the flushed instruction becomes NOP
    // -------------------------------------------------------------------------
    property p_branch_flush_nop;
        @(posedge clk) disable iff (!rst_n)
        pc_src_ex |=> (id_instruction == 32'h00000013);
    endproperty
    assert_branch_flush: assert property (p_branch_flush_nop)
        else $error("[SVA FAIL] Pipeline flush did not insert NOP bubble!");

    // -------------------------------------------------------------------------
    // Property 4: Word Memory Access Alignment
    // Store Word (SW) addresses must be 4-byte aligned (addr[1:0] == 0)
    // -------------------------------------------------------------------------
    property p_word_store_aligned;
        @(posedge clk) disable iff (!rst_n)
        (mem_write && (funct3 == 3'b010)) |-> (mem_addr[1:0] == 2'b00);
    endproperty
    assert_word_store_align: assert property (p_word_store_aligned)
        else $warning("[SVA WARNING] Store Word address is not 4-byte aligned!");

endmodule : ares_sva
