// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_hazard_unit.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable Hazard Detection & Pipeline Interlock Unit
//              - Injects 1-cycle stall bubble on Load-Use data collisions
//              - Flushes speculative instructions on taken branches/jumps
// ==============================================================================

`timescale 1ns / 1ps

module ares_hazard_unit
    import ares_pkg::*;
(
    // Source registers read by instruction currently in Decode (ID)
    input  logic [4:0]  if_id_rs1,
    input  logic [4:0]  if_id_rs2,

    // Instruction currently in Execute (EX)
    input  logic [4:0]  id_ex_rd,
    input  logic        id_ex_mem_read,  // High if instruction in EX is a LOAD (LW, LB, etc.)

    // Branch / Jump evaluation flag from EX stage
    input  logic        pc_src_ex,       // High if branch condition met or unconditional jump taken

    // Pipeline Control Interlocks
    output logic        stall_pc,        // Freeze Program Counter register
    output logic        stall_if_id,     // Freeze IF/ID pipeline register
    output logic        flush_if_id,     // Clear IF/ID register to NOP bubble
    output logic        flush_id_ex      // Clear ID/EX register to NOP bubble
);

    // -------------------------------------------------------------------------
    // Load-Use Hazard Detection
    //
    // Architectural Reality:
    // A Load instruction does not receive its valid data from the memory subsystem
    // until the END of the MEM stage. An instruction immediately behind it in Decode
    // needs the data at the START of its EX stage.
    //
    // Because data cannot travel backwards in time, forwarding ALONE is physically
    // impossible. Hardware MUST inject exactly 1 cycle of delay (a stall bubble)
    // so the load instruction can reach the MEM stage before data is forwarded.
    // -------------------------------------------------------------------------
    logic load_use_hazard;

    always_comb begin
        load_use_hazard = id_ex_mem_read && (id_ex_rd != 5'd0) &&
                          ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));
    end

    // -------------------------------------------------------------------------
    // Interlock Control Logic
    //
    // Priority Rule:
    // Control Hazard (Branch Taken) takes precedence over Load-Use Stall.
    // If a branch in EX is taken, the instructions in Decode and Fetch are on the
    // wrong speculative path and must be flushed, regardless of load hazards.
    // -------------------------------------------------------------------------
    always_comb begin
        // Priority 1: Control Hazard (Branch / Jump Taken in EX)
        if (pc_src_ex) begin
            stall_pc    = 1'b0;
            stall_if_id = 1'b0;
            flush_if_id = 1'b1; // Cancel instruction fetched into IF/ID
            flush_id_ex = 1'b1; // Cancel instruction currently in ID/EX
        end
        // Priority 2: Load-Use Data Hazard
        else if (load_use_hazard) begin
            stall_pc    = 1'b1; // Freeze PC so it does not fetch instruction N+2
            stall_if_id = 1'b1; // Freeze IF/ID so instruction N+1 stays in Decode
            flush_if_id = 1'b0;
            flush_id_ex = 1'b1; // Inject bubble into EX (de-asserts reg_write & mem_write)
        end
        // Priority 3: Normal In-Order Flow
        else begin
            stall_pc    = 1'b0;
            stall_if_id = 1'b0;
            flush_if_id = 1'b0;
            flush_id_ex = 1'b0;
        end
    end

endmodule : ares_hazard_unit
