// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipe_if_id.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: IF/ID Inter-Stage Pipeline Register (Fetch to Decode)
//              Supports synchronous stall (hold) and flush (bubble injection)
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipe_if_id
    import ares_pkg::*;
(
    input  logic             clk,
    input  logic             rst_n,

    // Hazard Control
    input  logic             stall,       // Active-high stall: freezes current register state
    input  logic             flush,       // Active-high flush: clears register to NOP (addi x0, x0, 0)

    // Stage Inputs (from IF)
    input  logic [XLEN-1:0]  if_pc,
    input  logic [XLEN-1:0]  if_instruction,

    // Stage Outputs (to ID)
    output logic [XLEN-1:0]  id_pc,
    output logic [XLEN-1:0]  id_instruction
);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_pc          <= 32'd0;
            id_instruction <= 32'h00000013; // NOP (addi x0, x0, 0)
        end else if (flush) begin
            id_pc          <= 32'd0;
            id_instruction <= 32'h00000013; // Bubble insertion
        end else if (!stall) begin
            id_pc          <= if_pc;
            id_instruction <= if_instruction;
        end
        // If stall == 1, retain previous state
    end

endmodule : ares_pipe_if_id
