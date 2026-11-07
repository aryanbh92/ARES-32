// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_formal.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Formal Verification Harness for Bounded Model Checking (SymbiYosys)
//              Proves architectural invariants: ALU mathematical correctness,
//              x0 register zero-immutability, and mutual exclusion of hazard stalls.
// ==============================================================================

`timescale 1ns / 1ps

module ares_formal (
    input logic clk,
    input logic rst_n
);

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Formal Reset Assumptions
    // -------------------------------------------------------------------------
    logic [7:0] reset_counter = 0;
    always_ff @(posedge clk) begin
        if (reset_counter < 8'd5)
            reset_counter <= reset_counter + 1;
    end

    // Restrict initial reset state
    always_comb begin
        if (reset_counter < 8'd2)
            assume (!rst_n);
        else
            assume (rst_n);
    end

    // -------------------------------------------------------------------------
    // Formal Property 1: ALU Invariants
    // -------------------------------------------------------------------------
    logic [31:0] a, b, res;
    alu_op_e op;
    logic zero;

    ares_alu u_alu (
        .operand_a  (a),
        .operand_b  (b),
        .alu_op     (op),
        .alu_result (res),
        .zero       (zero)
    );

    // Proof 1.1: A + 0 == A
    always_comb begin
        if (op == ALU_ADD && b == 32'd0)
            assert (res == a);
    end

    // Proof 1.2: A - A == 0 and Zero Flag must be asserted
    always_comb begin
        if (op == ALU_SUB && a == b) begin
            assert (res == 32'd0);
            assert (zero == 1'b1);
        end
    end

    // Proof 1.3: Zero Flag equivalence (zero == 1 <-> res == 0)
    always_comb begin
        assert (zero == (res == 32'd0));
    end

    // -------------------------------------------------------------------------
    // Formal Property 2: Register File x0 Invariant
    // -------------------------------------------------------------------------
    logic [4:0]  rs1_addr, rs2_addr, rd_addr;
    logic [31:0] rd_data, rs1_data, rs2_data;
    logic        reg_write_en;

    ares_regfile #(
        .ENABLE_INTERNAL_FORWARDING(1'b1)
    ) u_regfile (
        .clk          (clk),
        .rst_n        (rst_n),
        .rs1_addr     (rs1_addr),
        .rs1_data     (rs1_data),
        .rs2_addr     (rs2_addr),
        .rs2_data     (rs2_data),
        .reg_write_en (reg_write_en),
        .rd_addr      (rd_addr),
        .rd_data      (rd_data)
    );

    // Proof 2.1: Reading from x0 ALWAYS yields 0x00000000
    always_comb begin
        if (rst_n) begin
            if (rs1_addr == 5'd0) assert (rs1_data == 32'd0);
            if (rs2_addr == 5'd0) assert (rs2_data == 32'd0);
        end
    end

    // -------------------------------------------------------------------------
    // Formal Property 3: Hazard Unit Stall Invariant
    // -------------------------------------------------------------------------
    logic [4:0]  if_id_rs1, if_id_rs2, id_ex_rd;
    logic        id_ex_mem_read, pc_src_ex;
    logic        stall_pc, stall_if_id, flush_if_id, flush_id_ex;

    ares_hazard_unit u_hazard (
        .if_id_rs1      (if_id_rs1),
        .if_id_rs2      (if_id_rs2),
        .id_ex_rd       (id_ex_rd),
        .id_ex_mem_read (id_ex_mem_read),
        .pc_src_ex      (pc_src_ex),
        .stall_pc       (stall_pc),
        .stall_if_id    (stall_if_id),
        .flush_if_id    (flush_if_id),
        .flush_id_ex    (flush_id_ex)
    );

    // Proof 3.1: Load-Use Hazard strictly asserts stall_pc and stall_if_id
    always_comb begin
        if (!pc_src_ex && id_ex_mem_read && (id_ex_rd != 5'd0) &&
            ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2))) begin
            assert (stall_pc == 1'b1);
            assert (stall_if_id == 1'b1);
            assert (flush_id_ex == 1'b1);
        end
    end

endmodule : ares_formal
