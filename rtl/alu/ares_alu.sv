// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_alu.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable 32-bit Arithmetic Logic Unit (RV32I Base Integer ISA)
// Reference:   RISC-V Unprivileged Specification v20191213 (Chapter 2)
// ==============================================================================

`timescale 1ns / 1ps

module ares_alu
    import ares_pkg::*;
(
    input  logic [XLEN-1:0] operand_a,  // rs1 source value or PC (for AUIPC)
    input  logic [XLEN-1:0] operand_b,  // rs2 source value or sign-extended immediate
    input  alu_op_e         alu_op,     // 4-bit operation selector

    output logic [XLEN-1:0] alu_result, // 32-bit computation output
    output logic            zero        // Active-high zero flag (result == 0)
);

    // In RV32I, shift operations are strictly defined for 32-bit words,
    // meaning only the lower 5 bits of operand_b are valid shift amounts (2^5 = 32).
    // Hardware explicitly slices [4:0] to prevent wide barrel-shifter area bloat.
    logic [4:0] shamt;
    assign shamt = operand_b[4:0];

    // Combinational evaluation logic
    // Using always_comb to enforce pure combinational logic and prevent latch inference.
    always_comb begin
        case (alu_op)
            // --- Arithmetic Group ---
            // Two's complement addition and subtraction
            ALU_ADD: begin
                alu_result = operand_a + operand_b;
            end

            ALU_SUB: begin
                alu_result = operand_a - operand_b;
            end

            // --- Bitwise Boolean Logic Group ---
            ALU_AND: begin
                alu_result = operand_a & operand_b;
            end

            ALU_OR: begin
                alu_result = operand_a | operand_b;
            end

            ALU_XOR: begin
                alu_result = operand_a ^ operand_b;
            end

            // --- Barrel Shifter Group ---
            ALU_SLL: begin
                alu_result = operand_a << shamt;
            end

            ALU_SRL: begin
                // Logical right shift fills MSBs with zeros
                alu_result = operand_a >> shamt;
            end

            ALU_SRA: begin
                // Gotcha check: In IEEE 1800 SystemVerilog, the '>>>' operator performs
                // an arithmetic shift ONLY if the left-hand operand is formally signed.
                // Since operand_a is declared as unsigned logic [31:0], an explicit
                // $signed() cast is mandatory to preserve the sign bit on negative numbers.
                alu_result = $signed(operand_a) >>> shamt;
            end

            // --- Relational Comparison Group ---
            ALU_SLT: begin
                // Signed comparison: -1 (0xFFFFFFFF) < +1 (0x00000001) is TRUE
                alu_result = ($signed(operand_a) < $signed(operand_b)) ? 32'd1 : 32'd0;
            end

            ALU_SLTU: begin
                // Unsigned comparison: 4294967295 < 1 is FALSE
                alu_result = (operand_a < operand_b) ? 32'd1 : 32'd0;
            end

            default: begin
                // Safe default prevents latches if an unmapped opcode arrives
                alu_result = 32'd0;
            end
        endcase
    end

    // Zero flag: Generated in parallel for branch decision logic (BEQ / BNE)
    assign zero = (alu_result == 32'd0);

endmodule : ares_alu
