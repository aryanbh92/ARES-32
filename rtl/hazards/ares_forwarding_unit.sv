// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_forwarding_unit.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable Hazard Bypassing Unit for 5-Stage Pipeline
//              Resolves RAW (Read-After-Write) data dependencies via EX/MEM and
//              MEM/WB multiplexer routing with priority arbitration.
// ==============================================================================

`timescale 1ns / 1ps

module ares_forwarding_unit
    import ares_pkg::*;
(
    // Source registers read by the instruction currently in Execute (EX) stage
    input  logic [4:0]  id_ex_rs1,
    input  logic [4:0]  id_ex_rs2,

    // Destination register and write-enable of the instruction in Memory (MEM) stage
    input  logic [4:0]  ex_mem_rd,
    input  logic        ex_mem_reg_write,

    // Destination register and write-enable of the instruction in Writeback (WB) stage
    input  logic [4:0]  mem_wb_rd,
    input  logic        mem_wb_reg_write,

    // Forwarding select lines feeding the ALU operand multiplexers in EX:
    // 2'b00: No hazard; select operand from ID/EX pipeline register
    // 2'b10: Forward from EX/MEM pipeline stage (EX-to-EX bypass)
    // 2'b01: Forward from MEM/WB pipeline stage (MEM-to-EX bypass)
    output logic [1:0]  forward_a,
    output logic [1:0]  forward_b
);

    // -------------------------------------------------------------------------
    // Operand A Forwarding Logic
    //
    // Priority Rule:
    // EX/MEM hazard MUST have strict priority over MEM/WB hazard.
    // Example:
    //   add x1, x2, x3   (Instruction 1 - in MEM/WB)
    //   add x1, x1, x4   (Instruction 2 - in EX/MEM)
    //   add x5, x1, x6   (Instruction 3 - in EX)
    // Both previous instructions write to x1. Instruction 2 is younger and contains
    // the newest program-order value. Checking EX/MEM first ensures Instruction 3
    // receives the updated result from Instruction 2, not stale data from Instruction 1.
    // -------------------------------------------------------------------------
    always_comb begin
        // Case 1: EX-to-EX Forwarding (Most recent result)
        // Guard check: rd != 0 ensures we never forward from instructions targeting x0
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1)) begin
            forward_a = 2'b10;
        end
        // Case 2: MEM-to-EX Forwarding (Result from two cycles ago)
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1)) begin
            forward_a = 2'b01;
        end
        // Case 3: Default (No hazard)
        else begin
            forward_a = 2'b00;
        end
    end

    // -------------------------------------------------------------------------
    // Operand B Forwarding Logic
    // -------------------------------------------------------------------------
    always_comb begin
        // Case 1: EX-to-EX Forwarding
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2)) begin
            forward_b = 2'b10;
        end
        // Case 2: MEM-to-EX Forwarding
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2)) begin
            forward_b = 2'b01;
        end
        // Case 3: Default (No hazard)
        else begin
            forward_b = 2'b00;
        end
    end

endmodule : ares_forwarding_unit
