// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_imem.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable 4 KB Instruction Memory Model for Core Simulation
// ==============================================================================

`timescale 1ns / 1ps

module ares_imem
    import ares_pkg::*;
#(
    parameter int   MEM_DEPTH = 1024,      // Memory depth in 32-bit words (4 KB default)
    parameter string INIT_FILE = ""        // Optional hex initialization file path
)(
    input  logic [XLEN-1:0] addr,          // Byte address from Program Counter
    output logic [XLEN-1:0] instruction    // 32-bit fetched instruction word
);

    // 32-bit wide memory array
    logic [XLEN-1:0] mem [0:MEM_DEPTH-1];

    // Initialize memory array if hex file provided
    initial begin
        // Default to all NOPs (addi x0, x0, 0 -> 0x00000013)
        for (int i = 0; i < MEM_DEPTH; i++) begin
            mem[i] = 32'h00000013;
        end

        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end

    // Word-aligned word address index: discard low 2 byte-offset bits (addr[1:0])
    logic [$clog2(MEM_DEPTH)-1:0] word_idx;
    assign word_idx = addr[$clog2(MEM_DEPTH)+1:2];

    // Asynchronous read for single-cycle datapath
    assign instruction = (addr < (MEM_DEPTH * 4)) ? mem[word_idx] : 32'h00000013;

endmodule : ares_imem
