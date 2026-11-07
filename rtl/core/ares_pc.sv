// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pc.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable 32-bit Program Counter Register with synchronous enable
// ==============================================================================

`timescale 1ns / 1ps

module ares_pc
    import ares_pkg::*;
#(
    parameter logic [XLEN-1:0] RESET_VECTOR = 32'h00000000
)(
    input  logic             clk,           // Master clock
    input  logic             rst_n,         // Active-low asynchronous reset
    input  logic             pc_en,         // PC update enable (1 for normal execution)
    input  logic [XLEN-1:0]  next_pc,       // Next PC address to latch

    output logic [XLEN-1:0]  pc             // Current Program Counter address
);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= RESET_VECTOR;
        end else if (pc_en) begin
            pc <= next_pc;
        end
    end

endmodule : ares_pc
