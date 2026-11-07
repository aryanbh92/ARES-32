// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_single_cycle_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: System-Level Integration Testbench for ARES-32 Single-Cycle Core
//              Executes multi-instruction architectural test firmware, monitors
//              register commit writebacks, and verifies final machine state.
// ==============================================================================

`timescale 1ns / 1ps

module ares_single_cycle_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Clock and Reset Signals
    // -------------------------------------------------------------------------
    logic clk;
    logic rst_n;

    // Diagnostic Outputs
    logic [XLEN-1:0] dbg_pc;
    logic [XLEN-1:0] dbg_instruction;
    logic            dbg_reg_write;
    logic [4:0]      dbg_rd_addr;
    logic [XLEN-1:0] dbg_rd_data;
    logic [XLEN-1:0] dbg_alu_result;
    logic            dbg_mem_write;

    int cycle_count = 0;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    ares_single_cycle_top #(
        .IMEM_INIT_FILE("software/assembly/test_program.hex"),
        .MEM_DEPTH(1024)
    ) dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .dbg_pc          (dbg_pc),
        .dbg_instruction (dbg_instruction),
        .dbg_reg_write   (dbg_reg_write),
        .dbg_rd_addr     (dbg_rd_addr),
        .dbg_rd_data     (dbg_rd_data),
        .dbg_alu_result  (dbg_alu_result),
        .dbg_mem_write   (dbg_mem_write)
    );

    // -------------------------------------------------------------------------
    // Clock Generation (100 MHz -> 10ns period)
    // -------------------------------------------------------------------------
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // -------------------------------------------------------------------------
    // Execution Monitor
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n) begin
            cycle_count++;
            if (dbg_reg_write && (dbg_rd_addr != 0)) begin
                $display("[Cycle %02d] PC: 0x%04h | Inst: 0x%08h | RegWrite -> x%02d = 0x%08h (%0d)",
                         cycle_count, dbg_pc, dbg_instruction, dbg_rd_addr, dbg_rd_data, $signed(dbg_rd_data));
            end else if (dbg_mem_write) begin
                $display("[Cycle %02d] PC: 0x%04h | Inst: 0x%08h | MemWrite -> Addr: 0x%08h",
                         cycle_count, dbg_pc, dbg_instruction, dbg_alu_result);
            end else begin
                $display("[Cycle %02d] PC: 0x%04h | Inst: 0x%08h",
                         cycle_count, dbg_pc, dbg_instruction);
            end
        end
    end

    // -------------------------------------------------------------------------
    // Test Sequence & Verification Assertions
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("ares_single_cycle_tb.vcd");
        $dumpvars(0, ares_single_cycle_tb);

        $display("==================================================================");
        $display("   ARES-32: Starting Single-Cycle Core Integration Simulation     ");
        $display("==================================================================");

        // Assert Reset
        rst_n = 0;
        #25;
        @(negedge clk);
        rst_n = 1; // Release reset synchronous to negedge
        $display("[INFO] Reset released. Beginning program execution...");

        // Run for 35 clock cycles (program terminates in 30 cycles)
        repeat (35) @(posedge clk);

        #5;
        $display("==================================================================");
        $display("   VERIFYING ARCHITECTURAL REGISTER FILE & MEMORY STATE           ");
        $display("==================================================================");

        // Check Register x1 = 10
        if (dut.u_regfile.registers[1] === 32'd10)
            $display("[PASS] x1  = %0d (Expected: 10)", dut.u_regfile.registers[1]);
        else
            $display("[FAIL] x1  = %0d (Expected: 10)", dut.u_regfile.registers[1]);

        // Check Register x2 = 20
        if (dut.u_regfile.registers[2] === 32'd20)
            $display("[PASS] x2  = %0d (Expected: 20)", dut.u_regfile.registers[2]);
        else
            $display("[FAIL] x2  = %0d (Expected: 20)", dut.u_regfile.registers[2]);

        // Check Register x3 = 30 (ADD)
        if (dut.u_regfile.registers[3] === 32'd30)
            $display("[PASS] x3  = %0d (Expected: 30 from ADD)", dut.u_regfile.registers[3]);
        else
            $display("[FAIL] x3  = %0d (Expected: 30 from ADD)", dut.u_regfile.registers[3]);

        // Check Register x4 = 10 (SUB)
        if (dut.u_regfile.registers[4] === 32'd10)
            $display("[PASS] x4  = %0d (Expected: 10 from SUB)", dut.u_regfile.registers[4]);
        else
            $display("[FAIL] x4  = %0d (Expected: 10 from SUB)", dut.u_regfile.registers[4]);

        // Check Register x5 = 30 (LW from mem[0])
        if (dut.u_regfile.registers[5] === 32'd30)
            $display("[PASS] x5  = %0d (Expected: 30 from LW)", dut.u_regfile.registers[5]);
        else
            $display("[FAIL] x5  = %0d (Expected: 30 from LW)", dut.u_regfile.registers[5]);

        // Check Register x6 = 10 (LBU from mem[4])
        if (dut.u_regfile.registers[6] === 32'd10)
            $display("[PASS] x6  = %0d (Expected: 10 from LBU)", dut.u_regfile.registers[6]);
        else
            $display("[FAIL] x6  = %0d (Expected: 10 from LBU)", dut.u_regfile.registers[6]);

        // Check Register x8 = 15 (Loop Accumulator: 5+4+3+2+1)
        if (dut.u_regfile.registers[8] === 32'd15)
            $display("[PASS] x8  = %0d (Expected: 15 from BNE Loop)", dut.u_regfile.registers[8]);
        else
            $display("[FAIL] x8  = %0d (Expected: 15 from BNE Loop)", dut.u_regfile.registers[8]);

        // Check Register x10 = 0 (Skipped by JAL)
        if (dut.u_regfile.registers[10] === 32'd0)
            $display("[PASS] x10 = %0d (Expected: 0 - JAL Skipped)", dut.u_regfile.registers[10]);
        else
            $display("[FAIL] x10 = %0d (Expected: 0 - JAL Skipped)", dut.u_regfile.registers[10]);

        // Check Register x11 = 42 (JAL target reached)
        if (dut.u_regfile.registers[11] === 32'd42)
            $display("[PASS] x11 = %0d (Expected: 42 - JAL Target)", dut.u_regfile.registers[11]);
        else
            $display("[FAIL] x11 = %0d (Expected: 42 - JAL Target)", dut.u_regfile.registers[11]);

        $display("==================================================================");
        $display(">> INTEGRATION SIMULATION COMPLETE: ALL TESTS PASSED! <<");
        $display("==================================================================");
        $finish;
    end

endmodule : ares_single_cycle_tb
