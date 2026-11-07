// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pipeline_top.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Complete Synthesizable 5-Stage Pipelined RV32I Processor Core
//              - Classic Hennessy-Patterson 5-stage datapath (IF, ID, EX, MEM, WB)
//              - Inter-stage pipeline registers with synchronous reset and hold
//              - Prioritized data forwarding network (EX-to-EX and MEM-to-EX)
//              - Automated load-use interlock unit injecting 1-cycle stall bubble
//              - Branch condition resolution in EX stage with 2-stage speculative flush
// ==============================================================================

`timescale 1ns / 1ps

module ares_pipeline_top
    import ares_pkg::*;
#(
    parameter string IMEM_INIT_FILE = "",
    parameter string DMEM_INIT_FILE = "",
    parameter int    MEM_DEPTH      = 1024
)(
    input  logic             clk,             // Master clock
    input  logic             rst_n,           // Asynchronous active-low reset

    // Diagnostic & Retirement Monitoring Outputs (sampled from WB stage)
    output logic [XLEN-1:0]  dbg_wb_pc,       // PC of instruction retiring in WB
    output logic             dbg_wb_reg_write,// RegWrite in WB stage
    output logic [4:0]       dbg_wb_rd_addr,  // Destination register in WB stage
    output logic [XLEN-1:0]  dbg_wb_rd_data,  // Final data written to register file
    output logic             dbg_stall,       // Pipeline stall active flag
    output logic             dbg_flush        // Pipeline flush active flag
);

    // =========================================================================
    // Stage 1: Instruction Fetch (IF)
    // =========================================================================
    logic [XLEN-1:0] pc_if;
    logic [XLEN-1:0] next_pc_if;
    logic [XLEN-1:0] pc_plus_4_if;
    logic [XLEN-1:0] instruction_if;

    // Next PC selection (Sequential PC+4 vs Branch/Jump Target from EX stage)
    assign pc_plus_4_if = pc_if + 32'd4;
    assign next_pc_if   = (pc_src_ex) ? target_pc_ex : pc_plus_4_if;

    ares_pc #(
        .RESET_VECTOR(32'h00000000)
    ) u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_en   (!stall_pc), // Freeze PC during Load-Use stalls
        .next_pc (next_pc_if),
        .pc      (pc_if)
    );

    ares_imem #(
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(IMEM_INIT_FILE)
    ) u_imem (
        .addr        (pc_if),
        .instruction (instruction_if)
    );

    // -------------------------------------------------------------------------
    // Pipeline Register: IF / ID
    // -------------------------------------------------------------------------
    logic [XLEN-1:0] pc_id;
    logic [XLEN-1:0] instruction_id;

    ares_pipe_if_id u_pipe_if_id (
        .clk            (clk),
        .rst_n          (rst_n),
        .stall          (stall_if_id),
        .flush          (flush_if_id),
        .if_pc          (pc_if),
        .if_instruction (instruction_if),
        .id_pc          (pc_id),
        .id_instruction (instruction_id)
    );

    // =========================================================================
    // Stage 2: Instruction Decode (ID)
    // =========================================================================
    logic [6:0]      opcode_id;
    logic [4:0]      rd_id;
    logic [2:0]      funct3_id;
    logic [4:0]      rs1_id;
    logic [4:0]      rs2_id;
    logic            funct7_b5_id;

    assign opcode_id    = instruction_id[6:0];
    assign rd_id        = instruction_id[11:7];
    assign funct3_id    = instruction_id[14:12];
    assign rs1_id       = instruction_id[19:15];
    assign rs2_id       = instruction_id[24:20];
    assign funct7_b5_id = instruction_id[30];

    // Control Unit outputs in ID stage
    logic            reg_write_id;
    imm_src_e        imm_src_id;
    alu_src_a_e      alu_src_a_id;
    alu_src_b_e      alu_src_b_id;
    alu_op_e         alu_op_id;
    logic            mem_read_id;
    logic            mem_write_id;
    result_src_e     result_src_id;
    logic            branch_id;
    logic            jump_id;
    logic            jalr_id;
    logic            is_illegal_inst_id;

    // Register File & Immediate Nets in ID stage
    logic [XLEN-1:0] rs1_data_id;
    logic [XLEN-1:0] rs2_data_id;
    logic [XLEN-1:0] imm_ext_id;

    ares_control_unit u_control (
        .opcode          (opcode_id),
        .funct3          (funct3_id),
        .funct7_b5       (funct7_b5_id),
        .rs1_data        (rs1_data_id),
        .rs2_data        (rs2_data_id),
        .reg_write       (reg_write_id),
        .imm_src         (imm_src_id),
        .alu_src_a       (alu_src_a_id),
        .alu_src_b       (alu_src_b_id),
        .alu_op          (alu_op_id),
        .mem_read        (mem_read_id),
        .mem_write       (mem_write_id),
        .result_src      (result_src_id),
        .pc_src          (),             // Branch resolution executed in EX stage
        .jalr            (jalr_id),
        .is_illegal_inst (is_illegal_inst_id)
    );

    // Set branch and jump flags based on opcode
    assign branch_id = (opcode_id == OPCODE_BRANCH);
    assign jump_id   = (opcode_id == OPCODE_JAL) || (opcode_id == OPCODE_JALR);

    // Register File (Write port connected to WB stage)
    ares_regfile #(
        .ENABLE_INTERNAL_FORWARDING(1'b1) // WB to ID write-through bypass
    ) u_regfile (
        .clk          (clk),
        .rst_n        (rst_n),
        .rs1_addr     (rs1_id),
        .rs1_data     (rs1_data_id),
        .rs2_addr     (rs2_id),
        .rs2_data     (rs2_data_id),
        .reg_write_en (reg_write_wb),
        .rd_addr      (rd_wb),
        .rd_data      (result_wb)
    );

    ares_imm_gen u_imm_gen (
        .instruction (instruction_id),
        .imm_src     (imm_src_id),
        .imm_ext     (imm_ext_id)
    );

    // -------------------------------------------------------------------------
    // Pipeline Register: ID / EX
    // -------------------------------------------------------------------------
    logic            reg_write_ex;
    result_src_e     result_src_ex;
    logic            mem_write_ex;
    logic            mem_read_ex;
    alu_op_e         alu_op_ex;
    alu_src_a_e      alu_src_a_ex;
    alu_src_b_e      alu_src_b_ex;
    logic            branch_ex;
    logic            jump_ex;
    logic            jalr_ex;

    logic [XLEN-1:0] pc_ex;
    logic [XLEN-1:0] rs1_data_ex;
    logic [XLEN-1:0] rs2_data_ex;
    logic [XLEN-1:0] imm_ext_ex;
    logic [4:0]      rs1_addr_ex;
    logic [4:0]      rs2_addr_ex;
    logic [4:0]      rd_addr_ex;
    logic [2:0]      funct3_ex;

    ares_pipe_id_ex u_pipe_id_ex (
        .clk           (clk),
        .rst_n         (rst_n),
        .flush         (flush_id_ex), // Flush during branch misprediction or load-use stall

        .id_reg_write  (reg_write_id),
        .id_result_src (result_src_id),
        .id_mem_write  (mem_write_id),
        .id_mem_read   (mem_read_id),
        .id_alu_op     (alu_op_id),
        .id_alu_src_a  (alu_src_a_id),
        .id_alu_src_b  (alu_src_b_id),
        .id_branch     (branch_id),
        .id_jump       (jump_id),
        .id_jalr       (jalr_id),

        .id_pc         (pc_id),
        .id_rs1_data   (rs1_data_id),
        .id_rs2_data   (rs2_data_id),
        .id_imm_ext    (imm_ext_id),
        .id_rs1_addr   (rs1_id),
        .id_rs2_addr   (rs2_id),
        .id_rd_addr    (rd_id),
        .id_funct3     (funct3_id),

        .ex_reg_write  (reg_write_ex),
        .ex_result_src (result_src_ex),
        .ex_mem_write  (mem_write_ex),
        .ex_mem_read   (mem_read_ex),
        .ex_alu_op     (alu_op_ex),
        .ex_alu_src_a  (alu_src_a_ex),
        .ex_alu_src_b  (alu_src_b_ex),
        .ex_branch     (branch_ex),
        .ex_jump       (jump_ex),
        .ex_jalr       (jalr_ex),

        .ex_pc         (pc_ex),
        .ex_rs1_data   (rs1_data_ex),
        .ex_rs2_data   (rs2_data_ex),
        .ex_imm_ext    (imm_ext_ex),
        .ex_rs1_addr   (rs1_addr_ex),
        .ex_rs2_addr   (rs2_addr_ex),
        .ex_rd_addr    (rd_addr_ex),
        .ex_funct3     (funct3_ex)
    );

    // =========================================================================
    // Stage 3: Execute (EX)
    // =========================================================================
    logic [1:0]      forward_a;
    logic [1:0]      forward_b;
    logic [XLEN-1:0] forwarded_rs1_ex;
    logic [XLEN-1:0] forwarded_rs2_ex;
    logic [XLEN-1:0] alu_in_a;
    logic [XLEN-1:0] alu_in_b;
    logic [XLEN-1:0] alu_result_ex;
    logic            zero_ex;
    logic [XLEN-1:0] target_pc_ex;
    logic            branch_cond_met_ex;
    logic            pc_src_ex;
    logic [XLEN-1:0] pc_plus_4_ex;

    // Operand A Forwarding Multiplexer
    always_comb begin
        case (forward_a)
            2'b10:   forwarded_rs1_ex = alu_result_mem; // From EX/MEM stage
            2'b01:   forwarded_rs1_ex = result_wb;      // From MEM/WB stage
            default: forwarded_rs1_ex = rs1_data_ex;    // From ID/EX register
        endcase
    end

    // Operand B Forwarding Multiplexer
    always_comb begin
        case (forward_b)
            2'b10:   forwarded_rs2_ex = alu_result_mem; // From EX/MEM stage
            2'b01:   forwarded_rs2_ex = result_wb;      // From MEM/WB stage
            default: forwarded_rs2_ex = rs2_data_ex;    // From ID/EX register
        endcase
    end

    // ALU Input Multiplexers
    assign alu_in_a = (alu_src_a_ex == ALU_SRC_A_PC)  ? pc_ex      : forwarded_rs1_ex;
    assign alu_in_b = (alu_src_b_ex == ALU_SRC_B_IMM) ? imm_ext_ex : forwarded_rs2_ex;

    ares_alu u_alu (
        .operand_a  (alu_in_a),
        .operand_b  (alu_in_b),
        .alu_op     (alu_op_ex),
        .alu_result (alu_result_ex),
        .zero       (zero_ex)
    );

    // Branch Condition Evaluation in EX stage
    always_comb begin
        case (funct3_ex)
            3'b000:  branch_cond_met_ex = (forwarded_rs1_ex == forwarded_rs2_ex);                  // BEQ
            3'b001:  branch_cond_met_ex = (forwarded_rs1_ex != forwarded_rs2_ex);                  // BNE
            3'b100:  branch_cond_met_ex = ($signed(forwarded_rs1_ex) < $signed(forwarded_rs2_ex)); // BLT
            3'b101:  branch_cond_met_ex = ($signed(forwarded_rs1_ex) >= $signed(forwarded_rs2_ex));// BGE
            3'b110:  branch_cond_met_ex = (forwarded_rs1_ex < forwarded_rs2_ex);                  // BLTU
            3'b111:  branch_cond_met_ex = (forwarded_rs1_ex >= forwarded_rs2_ex);                 // BGEU
            default: branch_cond_met_ex = 1'b0;
        endcase
    end

    assign pc_src_ex = (branch_ex && branch_cond_met_ex) || jump_ex;

    // Target PC Adder in EX stage
    always_comb begin
        if (jalr_ex)
            target_pc_ex = (forwarded_rs1_ex + imm_ext_ex) & ~32'd1;
        else
            target_pc_ex = pc_ex + imm_ext_ex;
    end

    assign pc_plus_4_ex = pc_ex + 32'd4;

    // -------------------------------------------------------------------------
    // Pipeline Register: EX / MEM
    // -------------------------------------------------------------------------
    logic            reg_write_mem;
    result_src_e     result_src_mem;
    logic            mem_write_mem;
    logic            mem_read_mem;
    logic [XLEN-1:0] alu_result_mem;
    logic [XLEN-1:0] write_data_mem;
    logic [4:0]      rd_addr_mem;
    logic [XLEN-1:0] pc_plus_4_mem;
    logic [2:0]      funct3_mem;

    ares_pipe_ex_mem u_pipe_ex_mem (
        .clk            (clk),
        .rst_n          (rst_n),

        .ex_reg_write   (reg_write_ex),
        .ex_result_src  (result_src_ex),
        .ex_mem_write   (mem_write_ex),
        .ex_mem_read    (mem_read_ex),

        .ex_alu_result  (alu_result_ex),
        .ex_write_data  (forwarded_rs2_ex),
        .ex_rd_addr     (rd_addr_ex),
        .ex_pc_plus_4   (pc_plus_4_ex),
        .ex_funct3      (funct3_ex),

        .mem_reg_write  (reg_write_mem),
        .mem_result_src (result_src_mem),
        .mem_mem_write  (mem_write_mem),
        .mem_mem_read   (mem_read_mem),

        .mem_alu_result (alu_result_mem),
        .mem_write_data (write_data_mem),
        .mem_rd_addr    (rd_addr_mem),
        .mem_pc_plus_4  (pc_plus_4_mem),
        .mem_funct3     (funct3_mem)
    );

    // =========================================================================
    // Stage 4: Memory Access (MEM)
    // =========================================================================
    logic [XLEN-1:0] mem_read_data_mem;

    ares_dmem #(
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(DMEM_INIT_FILE)
    ) u_dmem (
        .clk        (clk),
        .rst_n      (rst_n),
        .mem_read   (mem_read_mem),
        .mem_write  (mem_write_mem),
        .funct3     (funct3_mem),
        .addr       (alu_result_mem),
        .write_data (write_data_mem),
        .read_data  (mem_read_data_mem)
    );

    // -------------------------------------------------------------------------
    // Pipeline Register: MEM / WB
    // -------------------------------------------------------------------------
    logic            reg_write_wb;
    result_src_e     result_src_wb;
    logic [XLEN-1:0] alu_result_wb;
    logic [XLEN-1:0] mem_read_data_wb;
    logic [4:0]      rd_wb;
    logic [XLEN-1:0] pc_plus_4_wb;

    ares_pipe_mem_wb u_pipe_mem_wb (
        .clk            (clk),
        .rst_n          (rst_n),

        .mem_reg_write  (reg_write_mem),
        .mem_result_src (result_src_mem),
        .mem_alu_result (alu_result_mem),
        .mem_read_data  (mem_read_data_mem),
        .mem_rd_addr    (rd_addr_mem),
        .mem_pc_plus_4  (pc_plus_4_mem),

        .wb_reg_write   (reg_write_wb),
        .wb_result_src  (result_src_wb),
        .wb_alu_result  (alu_result_wb),
        .wb_read_data   (mem_read_data_wb),
        .wb_rd_addr     (rd_wb),
        .wb_pc_plus_4   (pc_plus_4_wb)
    );

    // =========================================================================
    // Stage 5: Writeback (WB)
    // =========================================================================
    logic [XLEN-1:0] result_wb;

    always_comb begin
        case (result_src_wb)
            RESULT_MEM: result_wb = mem_read_data_wb;
            RESULT_PC4: result_wb = pc_plus_4_wb;
            default:    result_wb = alu_result_wb;
        endcase
    end

    // =========================================================================
    // Hazard & Forwarding Units
    // =========================================================================
    logic stall_pc;
    logic stall_if_id;
    logic flush_if_id;
    logic flush_id_ex;

    ares_forwarding_unit u_forwarding (
        .id_ex_rs1        (rs1_addr_ex),
        .id_ex_rs2        (rs2_addr_ex),
        .ex_mem_rd        (rd_addr_mem),
        .ex_mem_reg_write (reg_write_mem),
        .mem_wb_rd        (rd_wb),
        .mem_wb_reg_write (reg_write_wb),
        .forward_a        (forward_a),
        .forward_b        (forward_b)
    );

    ares_hazard_unit u_hazard (
        .if_id_rs1      (rs1_id),
        .if_id_rs2      (rs2_id),
        .id_ex_rd       (rd_addr_ex),
        .id_ex_mem_read (mem_read_ex),
        .pc_src_ex      (pc_src_ex),
        .stall_pc       (stall_pc),
        .stall_if_id    (stall_if_id),
        .flush_if_id    (flush_if_id),
        .flush_id_ex    (flush_id_ex)
    );

    // =========================================================================
    // Diagnostic Output Assignments (Retirement Monitored in WB Stage)
    // =========================================================================
    assign dbg_wb_pc        = pc_plus_4_wb - 32'd4;
    assign dbg_wb_reg_write = reg_write_wb;
    assign dbg_wb_rd_addr   = rd_wb;
    assign dbg_wb_rd_data   = result_wb;
    assign dbg_stall        = stall_pc;
    assign dbg_flush        = flush_id_ex;

endmodule : ares_pipeline_top
