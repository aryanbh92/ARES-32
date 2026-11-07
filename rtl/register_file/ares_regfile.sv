// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_regfile.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable 32x32-bit Architectural Register File (RV32I)
//              - Dual asynchronous read ports (rs1, rs2)
//              - Single synchronous write port (rd)
//              - Hardware x0 zero invariant (flip-flop pruning optimization)
//              - Configurable internal write-through bypass for WB-to-ID hazard mitigation
// ==============================================================================

`timescale 1ns / 1ps

module ares_regfile
    import ares_pkg::*;
#(
    // Parameter to enable same-cycle write-through forwarding from WB to ID
    parameter bit ENABLE_INTERNAL_FORWARDING = 1'b1
)(
    input  logic                   clk,          // Primary system clock
    input  logic                   rst_n,        // Asynchronous active-low master reset

    // Read Port 1 (Combinational / Asynchronous)
    input  logic [REG_ADDR_W-1:0]  rs1_addr,     // Register specifier [19:15]
    output logic [XLEN-1:0]        rs1_data,     // Read data bus 1

    // Read Port 2 (Combinational / Asynchronous)
    input  logic [REG_ADDR_W-1:0]  rs2_addr,     // Register specifier [24:20]
    output logic [XLEN-1:0]        rs2_data,     // Read data bus 2

    // Write Port (Clock-edge Synchronous)
    input  logic                   reg_write_en, // Write enable from WB stage
    input  logic [REG_ADDR_W-1:0]  rd_addr,      // Destination register [11:7]
    input  logic [XLEN-1:0]        rd_data       // Data to commit into register file
);

    // -------------------------------------------------------------------------
    // Physical Storage Array: Registers x1 through x31
    //
    // Physical Design Optimization Note:
    // The RISC-V specification mandates that register x0 permanently reads 0,
    // and all writes to x0 must be ignored. Rather than allocating 32 physical
    // D-flip-flops for x0 and wasting silicon area and clock power, we size
    // the array from index 1 to 31. Register x0 is tied to constant ground (0V).
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] registers [1:NUM_REGS-1];

    // -------------------------------------------------------------------------
    // Synchronous Write Logic
    // Commits on rising clock edge. Asynchronous reset clears registers x1-x31.
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset state: initialize architectural registers to zero
            for (int i = 1; i < NUM_REGS; i++) begin
                registers[i] <= 32'd0;
            end
        end else if (reg_write_en && (rd_addr != 5'd0)) begin
            // Guard write: never write to register index 0!
            registers[rd_addr] <= rd_data;
        end
    end

    // -------------------------------------------------------------------------
    // Read Port 1 Logic (rs1)
    // -------------------------------------------------------------------------
    always_comb begin
        if (rs1_addr == 5'd0) begin
            // x0 invariant: permanently returns zero
            rs1_data = 32'd0;
        end else if (ENABLE_INTERNAL_FORWARDING && reg_write_en && (rs1_addr == rd_addr)) begin
            // Internal forwarding bypass: If the instruction currently retiring in WB
            // is writing to the same register currently being fetched in ID, forward
            // the write data combinationally so the decode stage sees the updated value.
            rs1_data = rd_data;
        end else begin
            rs1_data = registers[rs1_addr];
        end
    end

    // -------------------------------------------------------------------------
    // Read Port 2 Logic (rs2)
    // -------------------------------------------------------------------------
    always_comb begin
        if (rs2_addr == 5'd0) begin
            // x0 invariant: permanently returns zero
            rs2_data = 32'd0;
        end else if (ENABLE_INTERNAL_FORWARDING && reg_write_en && (rs2_addr == rd_addr)) begin
            // Internal forwarding bypass
            rs2_data = rd_data;
        end else begin
            rs2_data = registers[rs2_addr];
        end
    end

endmodule : ares_regfile
