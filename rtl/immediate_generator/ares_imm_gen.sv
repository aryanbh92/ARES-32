// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_imm_gen.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable Immediate Generator & Sign-Extender (RV32I)
//              Decodes and sign-extends I, S, B, U, and J instruction formats.
//              Bit 0 is hardwired to 0 for B-Type and J-Type to enforce 2-byte alignment.
// ==============================================================================

`timescale 1ns / 1ps

module ares_imm_gen
    import ares_pkg::*;
(
    input  logic [XLEN-1:0] instruction, // Raw 32-bit fetched instruction word
    input  imm_src_e        imm_src,     // Immediate format selector (from Control Unit)
    output logic [XLEN-1:0] imm_ext      // 32-bit sign-extended immediate value
);

    // -------------------------------------------------------------------------
    // Combinational Immediate Extraction & Sign Extension
    // -------------------------------------------------------------------------
    always_comb begin
        case (imm_src)
            // I-Type: 12-bit signed immediate (ADDI, LW, JALR, etc.)
            // inst[31:20] -> imm[11:0]
            IMM_I: begin
                imm_ext = {{20{instruction[31]}}, instruction[31:20]};
            end

            // S-Type: 12-bit signed store immediate (SW, SH, SB)
            // inst[31:25] -> imm[11:5], inst[11:7] -> imm[4:0]
            IMM_S: begin
                imm_ext = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};
            end

            // B-Type: 13-bit signed branch offset (BEQ, BNE, BLT, etc.)
            // inst[31] -> imm[12], inst[7] -> imm[11], inst[30:25] -> imm[10:5], inst[11:8] -> imm[4:1], 0 -> imm[0]
            IMM_B: begin
                imm_ext = {{19{instruction[31]}}, 
                           instruction[31], 
                           instruction[7], 
                           instruction[30:25], 
                           instruction[11:8], 
                           1'b0};
            end

            // U-Type: 20-bit upper immediate (LUI, AUIPC)
            // inst[31:12] -> imm[31:12], imm[11:0] = 12'b0
            IMM_U: begin
                imm_ext = {instruction[31:12], 12'b0};
            end

            // J-Type: 21-bit signed jump offset (JAL)
            // inst[31] -> imm[20], inst[19:12] -> imm[19:12], inst[20] -> imm[11], inst[30:21] -> imm[10:1], 0 -> imm[0]
            IMM_J: begin
                imm_ext = {{11{instruction[31]}}, 
                           instruction[31], 
                           instruction[19:12], 
                           instruction[20], 
                           instruction[30:21], 
                           1'b0};
            end

            default: begin
                // Default to 0 to prevent latch inference
                imm_ext = 32'd0;
            end
        endcase
    end

endmodule : ares_imm_gen
