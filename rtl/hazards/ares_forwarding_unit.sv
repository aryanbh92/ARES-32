// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_forwarding_unit.sv
// Description: Synthesizable Data Forwarding Unit for 5-Stage Pipeline
//              Resolves RAW data hazards via EX-to-EX and MEM-to-EX bypasses.
// =============================================================================

`timescale 1ns / 1ps

module ares_forwarding_unit
    import ares_pkg::*;
(
    // Source register addresses from ID/EX stage
    input  logic [4:0]  id_ex_rs1,
    input  logic [4:0]  id_ex_rs2,

    // Destination register and write-enable from EX/MEM stage
    input  logic [4:0]  ex_mem_rd,
    input  logic        ex_mem_reg_write,

    // Destination register and write-enable from MEM/WB stage
    input  logic [4:0]  mem_wb_rd,
    input  logic        mem_wb_reg_write,

    // Forwarding multiplexer select lines (to EX stage)
    // 2'b00: From ID/EX register (no forwarding)
    // 2'b10: From EX/MEM stage (most recent)
    // 2'b01: From MEM/WB stage
    output logic [1:0]  forward_a,
    output logic [1:0]  forward_b
);

    // -------------------------------------------------------------------------
    // Forwarding Logic for ALU Operand A
    // -------------------------------------------------------------------------
    always_comb begin
        // Priority 1: EX/MEM Hazard (EX-to-EX Forwarding)
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1)) begin
            forward_a = 2'b10;
        end
        // Priority 2: MEM/WB Hazard (MEM-to-EX Forwarding)
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1)) begin
            forward_a = 2'b01;
        end
        // Default: No Hazard
        else begin
            forward_a = 2'b00;
        end
    end

    // -------------------------------------------------------------------------
    // Forwarding Logic for ALU Operand B
    // -------------------------------------------------------------------------
    always_comb begin
        // Priority 1: EX/MEM Hazard (EX-to-EX Forwarding)
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2)) begin
            forward_b = 2'b10;
        end
        // Priority 2: MEM/WB Hazard (MEM-to-EX Forwarding)
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2)) begin
            forward_b = 2'b01;
        end
        // Default: No Hazard
        else begin
            forward_b = 2'b00;
        end
    end

endmodule : ares_forwarding_unit
