// ==============================================================================
// Project:     ARES-32 Processor Core
// Module:      ares_pkg.sv
// Author:      Aryan (ARES-32 Architecture & Silicon Team)
// Description: Global architectural definitions, types, enumerations, and opcodes
// ==============================================================================

`ifndef ARES_PKG_SV
`define ARES_PKG_SV

package ares_pkg;

    // -------------------------------------------------------------------------
    // Word and Address Widths
    // -------------------------------------------------------------------------
    localparam int XLEN         = 32;
    localparam int REG_ADDR_W   = 5;
    localparam int NUM_REGS     = 32;

    // -------------------------------------------------------------------------
    // ALU Operation Control Codes (4-bit encoding)
    // -------------------------------------------------------------------------
    typedef enum logic [3:0] {
        ALU_ADD  = 4'b0000,  // Addition: A + B
        ALU_SUB  = 4'b0001,  // Subtraction: A - B
        ALU_SLL  = 4'b0010,  // Shift Left Logical: A << B[4:0]
        ALU_SLT  = 4'b0011,  // Set Less Than (Signed): (A < B) ? 1 : 0
        ALU_SLTU = 4'b0100,  // Set Less Than Unsigned: (A < B) ? 1 : 0
        ALU_XOR  = 4'b0101,  // Bitwise XOR: A ^ B
        ALU_SRL  = 4'b0110,  // Shift Right Logical: A >> B[4:0]
        ALU_SRA  = 4'b0111,  // Shift Right Arithmetic: A >>> B[4:0]
        ALU_OR   = 4'b1000,  // Bitwise OR: A | B
        ALU_AND  = 4'b1001   // Bitwise AND: A & B
    } alu_op_e;

    // -------------------------------------------------------------------------
    // RISC-V Base Opcode Categories (inst[6:0])
    // -------------------------------------------------------------------------
    typedef enum logic [6:0] {
        OPCODE_R_TYPE   = 7'b0110011, // ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND
        OPCODE_I_IMM    = 7'b0010011, // ADDI, SLLI, SLTI, SLTIU, XORI, SRLI, SRAI, ORI, ANDI
        OPCODE_LOAD     = 7'b0000011, // LB, LH, LW, LBU, LHU
        OPCODE_STORE    = 7'b0100011, // SB, SH, SW
        OPCODE_BRANCH   = 7'b1100011, // BEQ, BNE, BLT, BGE, BLTU, BGEU
        OPCODE_JAL      = 7'b1101111, // JAL
        OPCODE_JALR     = 7'b1100111, // JALR
        OPCODE_LUI      = 7'b0110111, // LUI
        OPCODE_AUIPC    = 7'b0010111, // AUIPC
        OPCODE_SYSTEM   = 7'b1110011  // ECALL, EBREAK, CSRRW, CSRRS, CSRRC, etc.
    } opcode_e;

    // -------------------------------------------------------------------------
    // Immediate Format Selection Codes
    // -------------------------------------------------------------------------
    typedef enum logic [2:0] {
        IMM_I = 3'b000,  // I-type: 12-bit signed immediate (ADDI, LW, JALR)
        IMM_S = 3'b001,  // S-type: 12-bit signed store immediate (SW, SH, SB)
        IMM_B = 3'b010,  // B-type: 13-bit signed branch offset (BEQ, BNE, BLT)
        IMM_U = 3'b011,  // U-type: 20-bit upper immediate (LUI, AUIPC)
        IMM_J = 3'b100   // J-type: 21-bit signed jump offset (JAL)
    } imm_src_e;

    // -------------------------------------------------------------------------
    // Result Writeback Selection Codes
    // -------------------------------------------------------------------------
    typedef enum logic [1:0] {
        RESULT_ALU = 2'b00,  // Write back ALU computational result
        RESULT_MEM = 2'b01,  // Write back Data Memory read word
        RESULT_PC4 = 2'b10,  // Write back PC + 4 (return address for JAL/JALR)
        RESULT_CSR = 2'b11   // Write back CSR read data
    } result_src_e;

    // -------------------------------------------------------------------------
    // Control & Status Register (CSR) Addresses (Standard Machine-Mode)
    // -------------------------------------------------------------------------
    localparam logic [11:0] CSR_MSTATUS   = 12'h300;
    localparam logic [11:0] CSR_MISA      = 12'h301;
    localparam logic [11:0] CSR_MIE       = 12'h304;
    localparam logic [11:0] CSR_MTVEC     = 12'h305;
    localparam logic [11:0] CSR_MEPC      = 12'h341;
    localparam logic [11:0] CSR_MCAUSE    = 12'h342;
    localparam logic [11:0] CSR_MTVAL     = 12'h343;
    localparam logic [11:0] CSR_MIP       = 12'h344;
    localparam logic [11:0] CSR_MCYCLE    = 12'hB00;
    localparam logic [11:0] CSR_MINSTRET  = 12'hB02;

    // -------------------------------------------------------------------------
    // CSR Instruction Function Codes (funct3[2:0])
    // -------------------------------------------------------------------------
    typedef enum logic [2:0] {
        CSR_NONE = 3'b000,
        CSR_RW   = 3'b001,  // Atomic Read/Write (CSRRW)
        CSR_RS   = 3'b010,  // Atomic Read & Set (CSRRS)
        CSR_RC   = 3'b011,  // Atomic Read & Clear (CSRRC)
        CSR_RWI  = 3'b101,  // Immediate Read/Write (CSRRWI)
        CSR_RSI  = 3'b110,  // Immediate Read & Set (CSRRSI)
        CSR_RCI  = 3'b111   // Immediate Read & Clear (CSRRCI)
    } csr_op_e;

    // -------------------------------------------------------------------------
    // Trap & Exception Cause Codes (mcause values)
    // -------------------------------------------------------------------------
    localparam logic [31:0] CAUSE_ILLEGAL_INSTRUCTION = 32'd2;
    localparam logic [31:0] CAUSE_BREAKPOINT          = 32'd3;
    localparam logic [31:0] CAUSE_LOAD_MISALIGNED     = 32'd4;
    localparam logic [31:0] CAUSE_STORE_MISALIGNED    = 32'd6;
    localparam logic [31:0] CAUSE_ECALL_MMODE         = 32'd11;

    // -------------------------------------------------------------------------
    // ALU Operand A Multiplexer Selection Codes
    // -------------------------------------------------------------------------
    typedef enum logic {
        ALU_SRC_A_RS1 = 1'b0, // Operand A is Register rs1_data
        ALU_SRC_A_PC  = 1'b1  // Operand A is Program Counter (PC) for AUIPC/JAL
    } alu_src_a_e;

    // -------------------------------------------------------------------------
    // ALU Operand B Multiplexer Selection Codes
    // -------------------------------------------------------------------------
    typedef enum logic {
        ALU_SRC_B_RS2 = 1'b0, // Operand B is Register rs2_data
        ALU_SRC_B_IMM = 1'b1  // Operand B is Sign-Extended Immediate (imm_ext)
    } alu_src_b_e;

endpackage : ares_pkg

`endif // ARES_PKG_SV
