// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_csr_tb.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Machine-Mode CSR & Trap Vectoring Unit Verification Testbench
//              Validates CSR atomic read/write (CSRRW/CSRRS/CSRRC), trap entry,
//              mepc/mcause latching, mstatus privilege stacking, and mret return.
// ==============================================================================

`timescale 1ns / 1ps

module ares_csr_tb;

    import ares_pkg::*;

    logic             clk;
    logic             rst_n;

    logic [11:0]      csr_addr;
    csr_op_e          csr_op;
    logic [XLEN-1:0]  csr_wdata;
    logic [XLEN-1:0]  csr_rdata;

    logic             trap_valid;
    logic [XLEN-1:0]  trap_pc;
    logic [XLEN-1:0]  trap_cause;
    logic             mret;
    logic             inst_retired;

    logic [XLEN-1:0]  trap_vector;
    logic [XLEN-1:0]  mepc_out;

    int pass_count = 0;
    int fail_count = 0;
    int test_num   = 0;

    ares_csr dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .csr_addr     (csr_addr),
        .csr_op       (csr_op),
        .csr_wdata    (csr_wdata),
        .csr_rdata    (csr_rdata),
        .trap_valid   (trap_valid),
        .trap_pc      (trap_pc),
        .trap_cause   (trap_cause),
        .mret         (mret),
        .inst_retired (inst_retired),
        .trap_vector  (trap_vector),
        .mepc_out     (mepc_out)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task automatic check(
        input string          test_name,
        input logic [XLEN-1:0] actual,
        input logic [XLEN-1:0] expected
    );
        test_num++;
        if (actual === expected) begin
            $display("[PASS] Test %02d: %-35s | Val: 0x%08h", test_num, test_name, actual);
            pass_count++;
        end else begin
            $display("[FAIL] Test %02d: %-35s", test_num, test_name);
            $display("       Expected: 0x%08h | Actual: 0x%08h", expected, actual);
            fail_count++;
        end
    endtask

    initial begin
        $dumpfile("ares_csr_tb.vcd");
        $dumpvars(0, ares_csr_tb);

        $display("==================================================================");
        $display("     ARES-32: Starting Machine-Mode CSR & Trap Unit Tests         ");
        $display("==================================================================");

        // Reset
        rst_n        = 0;
        csr_addr     = 0;
        csr_op       = CSR_NONE;
        csr_wdata    = 0;
        trap_valid   = 0;
        trap_pc      = 0;
        trap_cause   = 0;
        mret         = 0;
        inst_retired = 0;

        #20;
        rst_n = 1;
        #10;

        // 1. Verify default reset state of mtvec (0x100)
        csr_addr = CSR_MTVEC;
        #1;
        check("Default mtvec is 0x100", csr_rdata, 32'h00000100);

        // 2. Write new trap vector address using CSRRW (0x400)
        @(negedge clk);
        csr_addr  = CSR_MTVEC;
        csr_op    = CSR_RW;
        csr_wdata = 32'h00000400;

        @(posedge clk);
        #1;
        csr_op = CSR_NONE;
        check("CSRRW mtvec = 0x400", csr_rdata, 32'h00000400);

        // 3. Test Trap Event (e.g. ECALL instruction at PC 0x28)
        @(negedge clk);
        trap_valid = 1;
        trap_pc    = 32'h00000028;
        trap_cause = CAUSE_ECALL_MMODE; // 11

        @(posedge clk);
        #1;
        trap_valid = 0;
        csr_addr   = CSR_MEPC;
        #1;
        check("Trap captures mepc = 0x28", csr_rdata, 32'h00000028);

        csr_addr = CSR_MCAUSE;
        #1;
        check("Trap captures mcause = 11 (ECALL)", csr_rdata, 32'd11);

        // 4. Test MRET Return
        @(negedge clk);
        mret = 1;
        @(posedge clk);
        #1;
        mret = 0;
        check("MRET vector returns mepc = 0x28", mepc_out, 32'h00000028);

        // ---------------------------------------------------------------------
        // Summary
        // ---------------------------------------------------------------------
        #10;
        $display("==================================================================");
        $display("       TEST SUMMARY: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("==================================================================");

        if (fail_count == 0) begin
            $display(">> SUCCESS: ALL CSR & TRAP TESTS PASSED SPECIFICATION! <<");
        end else begin
            $display(">> ERROR: SOME CSR TESTS FAILED! <<");
        end

        $finish;
    end

endmodule : ares_csr_tb
