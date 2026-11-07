// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_csr.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Synthesizable Machine-Mode Control & Status Register (CSR) Unit
// Reference:   RISC-V Privileged Architecture Specification v20190608
//              Implements Zicsr extension, trap vectoring, mepc/mcause, and mret
// ==============================================================================

`timescale 1ns / 1ps

module ares_csr
    import ares_pkg::*;
(
    input  logic             clk,
    input  logic             rst_n,

    // Instruction CSR Access Interface
    input  logic [11:0]      csr_addr,       // 12-bit CSR address (inst[31:20])
    input  csr_op_e          csr_op,         // CSR operation type
    input  logic [XLEN-1:0]  csr_wdata,      // Data from rs1 or immediate
    output logic [XLEN-1:0]  csr_rdata,      // Old CSR value read back to rd

    // Trap / Exception Hardware Interface
    input  logic             trap_valid,     // Active-high trap request (ecall, illegal inst)
    input  logic [XLEN-1:0]  trap_pc,        // PC of the instruction causing the trap
    input  logic [XLEN-1:0]  trap_cause,     // Cause of exception (mcause value)
    input  logic             mret,           // Active-high MRET instruction execution
    input  logic             inst_retired,   // High when an instruction retires (for minstret)

    output logic [XLEN-1:0]  trap_vector,    // mtvec: Address to jump to on trap
    output logic [XLEN-1:0]  mepc_out        // mepc: Return address for MRET
);

    // -------------------------------------------------------------------------
    // Architectural Machine-Mode CSRs
    // -------------------------------------------------------------------------
    logic [31:0] csr_mstatus;
    logic [31:0] csr_mtvec;
    logic [31:0] csr_mepc;
    logic [31:0] csr_mcause;
    logic [31:0] csr_mtval;
    logic [63:0] csr_mcycle;
    logic [63:0] csr_minstret;

    // Hardwired MISA: RV32I Base (bit 30 is MXL=1 for 32-bit, bit 8 is 'I' extension)
    localparam logic [31:0] MISA_VALUE = (32'b01 << 30) | (1 << 8);

    // -------------------------------------------------------------------------
    // CSR Read Multiplexer (Combinational)
    // -------------------------------------------------------------------------
    always_comb begin
        case (csr_addr)
            CSR_MSTATUS:   csr_rdata = csr_mstatus;
            CSR_MISA:      csr_rdata = MISA_VALUE;
            CSR_MTVEC:     csr_rdata = csr_mtvec;
            CSR_MEPC:      csr_rdata = csr_mepc;
            CSR_MCAUSE:    csr_rdata = csr_mcause;
            CSR_MTVAL:     csr_rdata = csr_mtval;
            CSR_MCYCLE:    csr_rdata = csr_mcycle[31:0];
            CSR_MINSTRET:  csr_rdata = csr_minstret[31:0];
            default:       csr_rdata = 32'd0;
        endcase
    end

    // -------------------------------------------------------------------------
    // CSR Update Transformation Logic
    // -------------------------------------------------------------------------
    logic [31:0] next_csr_val;

    always_comb begin
        case (csr_op)
            CSR_RW,  CSR_RWI: next_csr_val = csr_wdata;
            CSR_RS,  CSR_RSI: next_csr_val = csr_rdata | csr_wdata;
            CSR_RC,  CSR_RCI: next_csr_val = csr_rdata & ~csr_wdata;
            default:          next_csr_val = csr_rdata;
        endcase
    end

    logic csr_write_en;
    assign csr_write_en = (csr_op != CSR_NONE);

    // -------------------------------------------------------------------------
    // Synchronous CSR State Register Updates & Trap Handling
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            csr_mstatus  <= 32'h00001800; // Machine mode, MPP=3 (bits 12:11)
            csr_mtvec    <= 32'h00000100; // Default trap vector handler at 0x100
            csr_mepc     <= 32'h00000000;
            csr_mcause   <= 32'h00000000;
            csr_mtval    <= 32'h00000000;
            csr_mcycle   <= 64'd0;
            csr_minstret <= 64'd0;
        end else begin
            // Free-running hardware performance counters
            csr_mcycle <= csr_mcycle + 64'd1;
            if (inst_retired) begin
                csr_minstret <= csr_minstret + 64'd1;
            end

            // 1. Exception / Trap Takes Highest Priority
            if (trap_valid) begin
                csr_mepc      <= trap_pc;
                csr_mcause    <= trap_cause;
                // mstatus: Save MIE (bit 3) into MPIE (bit 7), clear MIE
                csr_mstatus[7] <= csr_mstatus[3];
                csr_mstatus[3] <= 1'b0;
            end
            // 2. MRET Returns from Exception
            else if (mret) begin
                // Restore MIE <= MPIE, set MPIE <= 1
                csr_mstatus[3] <= csr_mstatus[7];
                csr_mstatus[7] <= 1'b1;
            end
            // 3. Software CSR Write Instruction
            else if (csr_write_en) begin
                case (csr_addr)
                    CSR_MSTATUS: csr_mstatus <= next_csr_val;
                    CSR_MTVEC:   csr_mtvec   <= {next_csr_val[31:2], 2'b00}; // Force 4-byte align
                    CSR_MEPC:    csr_mepc    <= {next_csr_val[31:2], 2'b00};
                    CSR_MCAUSE:  csr_mcause  <= next_csr_val;
                    CSR_MTVAL:   csr_mtval   <= next_csr_val;
                    default: ; // Read-only or unmapped CSRs ignore writes
                endcase
            end
        end
    end

    assign trap_vector = csr_mtvec;
    assign mepc_out    = csr_mepc;

endmodule : ares_csr
