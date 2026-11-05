// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_hazard_unit.sv
// Description: Synthesizable Hazard Detection Unit for 5-Stage Pipeline
//              - Detects Load-Use hazards and injects a 1-cycle stall bubble
//              - Handles Branch/Jump mispredictions by flushing speculative stages
// =============================================================================

`timescale 1ns / 1ps

module ares_hazard_unit
    import ares_pkg::*;
(
    // Source registers of instruction currently in Decode (ID) stage
    input  logic [4:0]  if_id_rs1,
    input  logic [4:0]  if_id_rs2,

    // Instruction in Execute (EX) stage
    input  logic [4:0]  id_ex_rd,
    input  logic        id_ex_mem_read,  // High if instruction in EX is a LOAD (LW, LB, etc.)

    // Branch / Jump Redirection in Execute stage
    input  logic        pc_src_ex,       // High if a branch or jump is taken in EX

    // Pipeline Control Outputs
    output logic        stall_pc,        // Freeze Program Counter
    output logic        stall_if_id,     // Freeze IF/ID register
    output logic        flush_if_id,     // Clear IF/ID register to NOP bubble
    output logic        flush_id_ex      // Clear ID/EX register to NOP bubble
);

    logic load_use_hazard;

    // -------------------------------------------------------------------------
    // Load-Use Hazard Condition:
    // If instruction in EX is a LOAD, and its destination matches either rs1 or rs2
    // of the instruction currently in Decode, we MUST stall for 1 cycle.
    // -------------------------------------------------------------------------
    always_comb begin
        load_use_hazard = id_ex_mem_read && (id_ex_rd != 5'd0) &&
                          ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));
    end

    // -------------------------------------------------------------------------
    // Pipeline Stall & Flush Control Logic
    // -------------------------------------------------------------------------
    always_comb begin
        // Case 1: Control Hazard (Branch or Jump Taken in EX)
        // Flush the speculative instructions in both IF/ID and ID/EX
        if (pc_src_ex) begin
            stall_pc    = 1'b0;
            stall_if_id = 1'b0;
            flush_if_id = 1'b1; // Cancel instruction fetched during branch delay
            flush_id_ex = 1'b1; // Cancel instruction in decode
        end
        // Case 2: Load-Use Data Hazard
        // Freeze PC and IF/ID, inject a bubble into ID/EX
        else if (load_use_hazard) begin
            stall_pc    = 1'b1; // Hold current PC
            stall_if_id = 1'b1; // Hold instruction in Decode
            flush_if_id = 1'b0;
            flush_id_ex = 1'b1; // Inject NOP bubble into EX
        end
        // Case 3: Normal Execution (No Hazards)
        else begin
            stall_pc    = 1'b0;
            stall_if_id = 1'b0;
            flush_if_id = 1'b0;
            flush_id_ex = 1'b0;
        end
    end

endmodule : ares_hazard_unit
