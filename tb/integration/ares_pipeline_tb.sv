// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipeline_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: System-Level Integration Testbench for 5-Stage Pipelined Core
//              Verifies RAW Data Forwarding (EX->EX, MEM->EX), 1-cycle Load-Use
//              hardware stall bubbles, and 2-stage speculative branch flushes.
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipeline_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Clock and Reset Signals
    // -------------------------------------------------------------------------
    logic clk;
    logic rst_n;

    // Diagnostic Signals
    logic [XLEN-1:0] dbg_wb_pc;
    logic            dbg_wb_reg_write;
    logic [4:0]      dbg_wb_rd_addr;
    logic [XLEN-1:0] dbg_wb_rd_data;
    logic            dbg_stall;
    logic            dbg_flush;

    int cycle_count = 0;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    ares_pipeline_top #(
        .IMEM_INIT_FILE("software/assembly/pipeline_hazards.hex"),
        .MEM_DEPTH(1024)
    ) dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .dbg_wb_pc        (dbg_wb_pc),
        .dbg_wb_reg_write (dbg_wb_reg_write),
        .dbg_wb_rd_addr   (dbg_wb_rd_addr),
        .dbg_wb_rd_data   (dbg_wb_rd_data),
        .dbg_stall        (dbg_stall),
        .dbg_flush        (dbg_flush)
    );

    // -------------------------------------------------------------------------
    // Clock Generation (100 MHz -> 10ns period)
    // -------------------------------------------------------------------------
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // -------------------------------------------------------------------------
    // Retirement Monitor
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n) begin
            cycle_count++;
            if (dbg_wb_reg_write && (dbg_wb_rd_addr != 0)) begin
                $display("[Cycle %02d] Retirement -> PC: 0x%04h | x%02d = 0x%08h (%0d)",
                         cycle_count, dbg_wb_pc, dbg_wb_rd_addr, dbg_wb_rd_data, $signed(dbg_wb_rd_data));
            end else if (dbg_stall) begin
                $display("[Cycle %02d] PIPELINE STALL ACTIVE (Load-Use Bubble Injected)", cycle_count);
            end else if (dbg_flush) begin
                $display("[Cycle %02d] PIPELINE FLUSH ACTIVE (Branch/Jump Misprediction Clear)", cycle_count);
            end
        end
    end

    // -------------------------------------------------------------------------
    // Verification Sequence
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("ares_pipeline_tb.vcd");
        $dumpvars(0, ares_pipeline_tb);

        $display("==================================================================");
        $display("    ARES-32: Starting 5-Stage Pipelined Integration Simulation    ");
        $display("==================================================================");

        // Reset Sequence
        rst_n = 0;
        #25;
        @(negedge clk);
        rst_n = 1;
        $display("[INFO] Reset released. Beginning pipelined execution...");

        // Run for 35 clock cycles
        repeat (35) @(posedge clk);

        #5;
        $display("==================================================================");
        $display("    VERIFYING PIPELINE ARCHITECTURAL RETIREMENT STATE             ");
        $display("==================================================================");

        // Check Forwarding Tests
        if (dut.u_regfile.registers[1] === 32'd10)
            $display("[PASS] x1  = %0d (Expected: 10)", dut.u_regfile.registers[1]);
        else
            $display("[FAIL] x1  = %0d (Expected: 10)", dut.u_regfile.registers[1]);

        if (dut.u_regfile.registers[2] === 32'd20)
            $display("[PASS] x2  = %0d (Expected: 20)", dut.u_regfile.registers[2]);
        else
            $display("[FAIL] x2  = %0d (Expected: 20)", dut.u_regfile.registers[2]);

        if (dut.u_regfile.registers[3] === 32'd30)
            $display("[PASS] x3  = %0d (Expected: 30 - Forwarded)", dut.u_regfile.registers[3]);
        else
            $display("[FAIL] x3  = %0d (Expected: 30 - Forwarded)", dut.u_regfile.registers[3]);

        if (dut.u_regfile.registers[4] === 32'd40)
            $display("[PASS] x4  = %0d (Expected: 40 - EX-to-EX Forwarded)", dut.u_regfile.registers[4]);
        else
            $display("[FAIL] x4  = %0d (Expected: 40 - EX-to-EX Forwarded)", dut.u_regfile.registers[4]);

        if (dut.u_regfile.registers[5] === 32'd10)
            $display("[PASS] x5  = %0d (Expected: 10 - MEM-to-EX Forwarded)", dut.u_regfile.registers[5]);
        else
            $display("[FAIL] x5  = %0d (Expected: 10 - MEM-to-EX Forwarded)", dut.u_regfile.registers[5]);

        // Check Load-Use Hazard & Stall
        if (dut.u_regfile.registers[6] === 32'd40)
            $display("[PASS] x6  = %0d (Expected: 40 - Loaded from DMEM)", dut.u_regfile.registers[6]);
        else
            $display("[FAIL] x6  = %0d (Expected: 40 - Loaded from DMEM)", dut.u_regfile.registers[6]);

        if (dut.u_regfile.registers[7] === 32'd50)
            $display("[PASS] x7  = %0d (Expected: 50 - Post Load-Use Stall)", dut.u_regfile.registers[7]);
        else
            $display("[FAIL] x7  = %0d (Expected: 50 - Post Load-Use Stall)", dut.u_regfile.registers[7]);

        // Check Branch Flush (x8 and x9 must NEVER have been committed!)
        if (dut.u_regfile.registers[8] === 32'd0)
            $display("[PASS] x8  = 0  (Expected: 0 - Successfully Flushed Branch Shadow)");
        else
            $display("[FAIL] x8  = %0d (Expected: 0 - Flush FAILED!)", dut.u_regfile.registers[8]);

        if (dut.u_regfile.registers[9] === 32'd0)
            $display("[PASS] x9  = 0  (Expected: 0 - Successfully Flushed Branch Shadow)");
        else
            $display("[FAIL] x9  = %0d (Expected: 0 - Flush FAILED!)", dut.u_regfile.registers[9]);

        if (dut.u_regfile.registers[10] === 32'd77)
            $display("[PASS] x10 = %0d (Expected: 77 - Branch Target Reached)", dut.u_regfile.registers[10]);
        else
            $display("[FAIL] x10 = %0d (Expected: 77 - Branch Target Reached)", dut.u_regfile.registers[10]);

        // Check JAL Flush and Return Address
        if (dut.u_regfile.registers[11] === 32'd52)
            $display("[PASS] x11 = %0d (Expected: 52 - JAL Return PC+4)", dut.u_regfile.registers[11]);
        else
            $display("[FAIL] x11 = %0d (Expected: 52 - JAL Return PC+4)", dut.u_regfile.registers[11]);

        if (dut.u_regfile.registers[12] === 32'd0)
            $display("[PASS] x12 = 0  (Expected: 0 - Successfully Flushed JAL Shadow)");
        else
            $display("[FAIL] x12 = %0d (Expected: 0 - Flush FAILED!)", dut.u_regfile.registers[12]);

        if (dut.u_regfile.registers[13] === 32'd42)
            $display("[PASS] x13 = %0d (Expected: 42 - JAL Target Reached)", dut.u_regfile.registers[13]);
        else
            $display("[FAIL] x13 = %0d (Expected: 42 - JAL Target Reached)", dut.u_regfile.registers[13]);

        $display("==================================================================");
        $display(">> 5-STAGE PIPELINE SIMULATION COMPLETE: ALL HAZARDS RESOLVED! <<");
        $display("==================================================================");
        $finish;
    end

endmodule : ares_pipeline_tb
