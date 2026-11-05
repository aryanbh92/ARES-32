// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_alu.sv
// Description: Synthesizable 32-bit Arithmetic Logic Unit for RV32I
// =============================================================================

`timescale 1ns / 1ps

module ares_alu
    import ares_pkg::*;
(
    input  logic [XLEN-1:0] operand_a,  // First 32-bit source operand (typically rs1)
    input  logic [XLEN-1:0] operand_b,  // Second 32-bit source operand (rs2 or immediate)
    input  alu_op_e         alu_op,     // 4-bit ALU operation selector

    output logic [XLEN-1:0] alu_result, // 32-bit computational output
    output logic            zero        // Active-high zero flag: asserted when alu_result == 0
);

    // -------------------------------------------------------------------------
    // Shift amount extraction: RISC-V RV32I shifts use only the lower 5 bits
    // -------------------------------------------------------------------------
    logic [4:0] shamt;
    assign shamt = operand_b[4:0];

    // -------------------------------------------------------------------------
    // Combinational ALU Datapath
    // -------------------------------------------------------------------------
    always_comb begin
        case (alu_op)
            // Arithmetic Operations
            ALU_ADD: begin
                alu_result = operand_a + operand_b;
            end

            ALU_SUB: begin
                alu_result = operand_a - operand_b;
            end

            // Logical Operations
            ALU_AND: begin
                alu_result = operand_a & operand_b;
            end

            ALU_OR: begin
                alu_result = operand_a | operand_b;
            end

            ALU_XOR: begin
                alu_result = operand_a ^ operand_b;
            end

            // Shift Operations
            ALU_SLL: begin
                alu_result = operand_a << shamt;
            end

            ALU_SRL: begin
                alu_result = operand_a >> shamt;
            end

            ALU_SRA: begin
                // Note: Explicit $signed() cast is mandatory in SystemVerilog.
                // Without $signed(), the '>>>' operator performs a logical shift!
                alu_result = $signed(operand_a) >>> shamt;
            end

            // Comparison Operations (Set Less Than)
            ALU_SLT: begin
                // Signed comparison: 1 if A < B signed, 0 otherwise
                alu_result = ($signed(operand_a) < $signed(operand_b)) ? 32'd1 : 32'd0;
            end

            ALU_SLTU: begin
                // Unsigned comparison: 1 if A < B unsigned, 0 otherwise
                alu_result = (operand_a < operand_b) ? 32'd1 : 32'd0;
            end

            default: begin
                // Default assignment prevents latch inference during synthesis
                alu_result = 32'd0;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Status Flags
    // -------------------------------------------------------------------------
    // Zero flag: Evaluated in parallel with result; used for branch resolution (BEQ/BNE)
    assign zero = (alu_result == 32'd0);

endmodule : ares_alu
