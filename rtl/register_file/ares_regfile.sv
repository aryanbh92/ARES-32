// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_regfile.sv
// Description: Synthesizable 32x32-bit Architectural Register File (RV32I)
//              - 2 Asynchronous Read Ports (rs1, rs2)
//              - 1 Synchronous Write Port (rd)
//              - Hardwired zero protection on x0
//              - Configurable internal write-through bypassing
// =============================================================================

`timescale 1ns / 1ps

module ares_regfile
    import ares_pkg::*;
#(
    parameter bit ENABLE_INTERNAL_FORWARDING = 1'b1
)(
    input  logic                   clk,          // Master clock
    input  logic                   rst_n,        // Active-low asynchronous reset

    // Read Port 1
    input  logic [REG_ADDR_W-1:0]  rs1_addr,     // Source Register 1 address [4:0]
    output logic [XLEN-1:0]        rs1_data,     // Source Register 1 read data [31:0]

    // Read Port 2
    input  logic [REG_ADDR_W-1:0]  rs2_addr,     // Source Register 2 address [4:0]
    output logic [XLEN-1:0]        rs2_data,     // Source Register 2 read data [31:0]

    // Write Port
    input  logic                   reg_write_en, // Synchronous write enable (active-high)
    input  logic [REG_ADDR_W-1:0]  rd_addr,      // Destination register address [4:0]
    input  logic [XLEN-1:0]        rd_data       // Data to be written into rd [31:0]
);

    // -------------------------------------------------------------------------
    // Internal Register Array: 31 physical registers (x1 to x31)
    // Register x0 is NOT physically allocated in flip-flops to conserve area.
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] registers [1:NUM_REGS-1];

    // -------------------------------------------------------------------------
    // Synchronous Write Logic (Clocked on posedge clk, with async active-low reset)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset all architectural registers x1-x31 to 0
            for (int i = 1; i < NUM_REGS; i++) begin
                registers[i] <= 32'd0;
            end
        end else if (reg_write_en && (rd_addr != 5'd0)) begin
            // Write only if write-enable is asserted AND destination is NOT x0
            registers[rd_addr] <= rd_data;
        end
    end

    // -------------------------------------------------------------------------
    // Asynchronous Read Ports (Combinational)
    // -------------------------------------------------------------------------
    // Read Port 1 (rs1)
    always_comb begin
        if (rs1_addr == 5'd0) begin
            // Invariant: x0 permanently reads as zero
            rs1_data = 32'd0;
        end else if (ENABLE_INTERNAL_FORWARDING && reg_write_en && (rs1_addr == rd_addr)) begin
            // Write-through bypass: Forward new write data immediately if reading same address
            rs1_data = rd_data;
        end else begin
            rs1_data = registers[rs1_addr];
        end
    end

    // Read Port 2 (rs2)
    always_comb begin
        if (rs2_addr == 5'd0) begin
            // Invariant: x0 permanently reads as zero
            rs2_data = 32'd0;
        end else if (ENABLE_INTERNAL_FORWARDING && reg_write_en && (rs2_addr == rd_addr)) begin
            // Write-through bypass: Forward new write data immediately if reading same address
            rs2_data = rd_data;
        end else begin
            rs2_data = registers[rs2_addr];
        end
    end

endmodule : ares_regfile
