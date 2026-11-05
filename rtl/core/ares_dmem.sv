// =============================================================================
// Project: ARES-32 (Advanced RISC-V Engineering & Silicon Platform)
// Module:  ares_dmem.sv
// Description: Synthesizable Data Memory Subsystem for RV32I
//              - Implements 4-bit write-strobe (wstrb) for SB, SH, SW
//              - Implements byte alignment and sign/zero-extension for LB, LH, LW, LBU, LHU
// =============================================================================

`timescale 1ns / 1ps

module ares_dmem
    import ares_pkg::*;
#(
    parameter int   MEM_DEPTH = 1024,      // Depth in 32-bit words (4 KB default)
    parameter string INIT_FILE = ""
)(
    input  logic             clk,          // Master clock
    input  logic             rst_n,        // Asynchronous reset

    // Memory Access Control
    input  logic             mem_read,     // Active-high read enable
    input  logic             mem_write,    // Active-high write enable
    input  logic [2:0]       funct3,       // Width qualifier: SB/SH/SW or LB/LH/LW/LBU/LHU

    // Address & Data Buses
    input  logic [XLEN-1:0]  addr,         // 32-bit byte address from ALU
    input  logic [XLEN-1:0]  write_data,   // 32-bit store data from rs2
    output logic [XLEN-1:0]  read_data     // 32-bit aligned and sign-extended load data
);

    // -------------------------------------------------------------------------
    // Memory Storage: 4 Byte-Wide Memory Lanes
    // -------------------------------------------------------------------------
    logic [7:0] mem_b0 [0:MEM_DEPTH-1];
    logic [7:0] mem_b1 [0:MEM_DEPTH-1];
    logic [7:0] mem_b2 [0:MEM_DEPTH-1];
    logic [7:0] mem_b3 [0:MEM_DEPTH-1];

    // Word index and byte offset
    logic [$clog2(MEM_DEPTH)-1:0] word_idx;
    logic [1:0]                   byte_offset;

    assign word_idx    = addr[$clog2(MEM_DEPTH)+1:2];
    assign byte_offset = addr[1:0];

    // -------------------------------------------------------------------------
    // Store Logic: 4-bit Write Strobe Generation & Byte Lane Steering
    // -------------------------------------------------------------------------
    logic [3:0]  wstrb;
    logic [31:0] steered_wdata;

    always_comb begin
        wstrb         = 4'b0000;
        steered_wdata = 32'd0;

        if (mem_write) begin
            case (funct3)
                // SB: Store Byte
                3'b000: begin
                    case (byte_offset)
                        2'b00: begin wstrb = 4'b0001; steered_wdata[7:0]   = write_data[7:0]; end
                        2'b01: begin wstrb = 4'b0010; steered_wdata[15:8]  = write_data[7:0]; end
                        2'b10: begin wstrb = 4'b0100; steered_wdata[23:16] = write_data[7:0]; end
                        2'b11: begin wstrb = 4'b1000; steered_wdata[31:24] = write_data[7:0]; end
                    endcase
                end

                // SH: Store Halfword
                3'b001: begin
                    if (byte_offset[1] == 1'b0) begin
                        wstrb = 4'b0011;
                        steered_wdata[15:0] = write_data[15:0];
                    end else begin
                        wstrb = 4'b1100;
                        steered_wdata[31:16] = write_data[15:0];
                    end
                end

                // SW: Store Word
                3'b010: begin
                    wstrb         = 4'b1111;
                    steered_wdata = write_data;
                end

                default: begin
                    wstrb         = 4'b0000;
                    steered_wdata = 32'd0;
                end
            endcase
        end
    end

    // Synchronous Write Execution
    always_ff @(posedge clk) begin
        if (wstrb[0]) mem_b0[word_idx] <= steered_wdata[7:0];
        if (wstrb[1]) mem_b1[word_idx] <= steered_wdata[15:8];
        if (wstrb[2]) mem_b2[word_idx] <= steered_wdata[23:16];
        if (wstrb[3]) mem_b3[word_idx] <= steered_wdata[31:24];
    end

    // -------------------------------------------------------------------------
    // Raw Word Read
    // -------------------------------------------------------------------------
    logic [31:0] raw_read_word;
    assign raw_read_word = {mem_b3[word_idx], mem_b2[word_idx], mem_b1[word_idx], mem_b0[word_idx]};

    // -------------------------------------------------------------------------
    // Load Logic: Byte/Halfword Alignment & Sign/Zero Extension
    // -------------------------------------------------------------------------
    always_comb begin
        if (!mem_read) begin
            read_data = 32'd0;
        end else begin
            case (funct3)
                // LB: Load Byte (Signed)
                3'b000: begin
                    case (byte_offset)
                        2'b00: read_data = {{24{raw_read_word[7]}},  raw_read_word[7:0]};
                        2'b01: read_data = {{24{raw_read_word[15]}}, raw_read_word[15:8]};
                        2'b10: read_data = {{24{raw_read_word[23]}}, raw_read_word[23:16]};
                        2'b11: read_data = {{24{raw_read_word[31]}}, raw_read_word[31:24]};
                    endcase
                end

                // LH: Load Halfword (Signed)
                3'b001: begin
                    if (byte_offset[1] == 1'b0)
                        read_data = {{16{raw_read_word[15]}}, raw_read_word[15:0]};
                    else
                        read_data = {{16{raw_read_word[31]}}, raw_read_word[31:16]};
                end

                // LW: Load Word
                3'b010: begin
                    read_data = raw_read_word;
                end

                // LBU: Load Byte Unsigned (Zero-Extended)
                3'b100: begin
                    case (byte_offset)
                        2'b00: read_data = {24'd0, raw_read_word[7:0]};
                        2'b01: read_data = {24'd0, raw_read_word[15:8]};
                        2'b10: read_data = {24'd0, raw_read_word[23:16]};
                        2'b11: read_data = {24'd0, raw_read_word[31:24]};
                    endcase
                end

                // LHU: Load Halfword Unsigned (Zero-Extended)
                3'b101: begin
                    if (byte_offset[1] == 1'b0)
                        read_data = {16'd0, raw_read_word[15:0]};
                    else
                        read_data = {16'd0, raw_read_word[31:16]};
                end

                default: begin
                    read_data = raw_read_word;
                end
            endcase
        end
    end

endmodule : ares_dmem
