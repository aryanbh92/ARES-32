// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_regfile_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Architectural Register File Verification Testbench
//              Validates hardwired zero invariance (x0), dual asynchronous read
//              ports, synchronous write commit, and write-through internal bypass.
// ==============================================================================

`timescale 1ns / 1ps

module ares_regfile_tb;

    import ares_pkg::*;

    // -------------------------------------------------------------------------
    // Testbench Signals
    // -------------------------------------------------------------------------
    logic                  clk;
    logic                  rst_n;

    logic [REG_ADDR_W-1:0] rs1_addr;
    logic [XLEN-1:0]       rs1_data;

    logic [REG_ADDR_W-1:0] rs2_addr;
    logic [XLEN-1:0]       rs2_data;

    logic                  reg_write_en;
    logic [REG_ADDR_W-1:0] rd_addr;
    logic [XLEN-1:0]       rd_data;

    int pass_count = 0;
    int fail_count = 0;
    int test_num   = 0;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    ares_regfile #(
        .ENABLE_INTERNAL_FORWARDING(1'b1)
    ) dut (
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

    // -------------------------------------------------------------------------
    // Clock Generation (100 MHz -> 10ns period)
    // -------------------------------------------------------------------------
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // -------------------------------------------------------------------------
    // Helper Check Task
    // -------------------------------------------------------------------------
    task automatic check_reads(
        input string          test_name,
        input logic [XLEN-1:0] expected_rs1,
        input logic [XLEN-1:0] expected_rs2
    );
        test_num++;
        #1; // Sample after combinational settling
        if ((rs1_data === expected_rs1) && (rs2_data === expected_rs2)) begin
            $display("[PASS] Test %02d: %-35s | rs1: 0x%08h | rs2: 0x%08h", 
                     test_num, test_name, rs1_data, rs2_data);
            pass_count++;
        end else begin
            $display("[FAIL] Test %02d: %-35s", test_num, test_name);
            $display("       Expected -> rs1: 0x%08h, rs2: 0x%08h", expected_rs1, expected_rs2);
            $display("       Actual   -> rs1: 0x%08h, rs2: 0x%08h", rs1_data, rs2_data);
            fail_count++;
        end
    endtask

    // -------------------------------------------------------------------------
    // Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("ares_regfile_tb.vcd");
        $dumpvars(0, ares_regfile_tb);

        $display("==================================================================");
        $display("     ARES-32: Starting Architectural Register File Unit Tests     ");
        $display("==================================================================");

        // 1. Initial State & Reset
        rst_n        = 0;
        reg_write_en = 0;
        rd_addr      = 0;
        rd_data      = 0;
        rs1_addr     = 0;
        rs2_addr     = 0;

        #20;
        rst_n = 1; // Release reset
        #10;

        // Verify initial reset state: x0 and x1 must be 0
        rs1_addr = 5'd0;
        rs2_addr = 5'd1;
        check_reads("Reset: x0 == 0 and x1 == 0", 32'd0, 32'd0);

        // 2. CRITICAL TEST: Writing to x0 must be ignored!
        @(negedge clk);
        reg_write_en = 1;
        rd_addr      = 5'd0;
        rd_data      = 32'hDEADBEEF;

        @(posedge clk); // Clock in write attempt
        #1;
        rs1_addr = 5'd0;
        rs2_addr = 5'd0;
        check_reads("x0 Invariant: Write DEADBEEF to x0", 32'h00000000, 32'h00000000);

        // 3. Write to Register x1
        @(negedge clk);
        reg_write_en = 1;
        rd_addr      = 5'd1;
        rd_data      = 32'h12345678;

        @(posedge clk);
        #1;
        reg_write_en = 0;
        rs1_addr     = 5'd1;
        rs2_addr     = 5'd0;
        check_reads("Write x1: Read x1 on rs1, x0 on rs2", 32'h12345678, 32'h00000000);

        // 4. Write to Register x2 and verify simultaneous dual-read
        @(negedge clk);
        reg_write_en = 1;
        rd_addr      = 5'd2;
        rd_data      = 32'hA5A5C3C3;

        @(posedge clk);
        #1;
        reg_write_en = 0;
        rs1_addr     = 5'd1;
        rs2_addr     = 5'd2;
        check_reads("Dual-Read: Simultaneous rs1=x1, rs2=x2", 32'h12345678, 32'hA5A5C3C3);

        // 5. Test Write Enable Inactive: Data must NOT change
        @(negedge clk);
        reg_write_en = 0; // Disabled!
        rd_addr      = 5'd1;
        rd_data      = 32'hFFFFFFFF;

        @(posedge clk);
        #1;
        rs1_addr = 5'd1;
        rs2_addr = 5'd2;
        check_reads("Write Enable=0: x1 must not change", 32'h12345678, 32'hA5A5C3C3);

        // 6. Test Write-Through Bypassing (Internal Forwarding)
        // Set up write to x10, and read x10 on rs1 combinationally in the SAME cycle
        @(negedge clk);
        reg_write_en = 1;
        rd_addr      = 5'd10;
        rd_data      = 32'hCAFECAFE;
        rs1_addr     = 5'd10; // Read address matches write address!
        rs2_addr     = 5'd0;

        #2; // Before the clock edge arrives!
        check_reads("Internal Bypass: Forwarding to rs1", 32'hCAFECAFE, 32'd0);

        @(posedge clk);
        #1;
        reg_write_en = 0;
        check_reads("Post-Clock Latch: x10 persists", 32'hCAFECAFE, 32'd0);

        // ---------------------------------------------------------------------
        // Summary
        // ---------------------------------------------------------------------
        #10;
        $display("==================================================================");
        $display("       TEST SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("==================================================================");

        if (fail_count == 0) begin
            $display(">> SUCCESS: ALL REGISTER FILE TESTS PASSED SPECIFICATION! <<");
        end else begin
            $display(">> ERROR: SOME REGISTER FILE TESTS FAILED! <<");
        end

        $finish;
    end

endmodule : ares_regfile_tb
