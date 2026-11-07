# ==============================================================================
# Project:     ARES-32 Processor Core
# Program:     test_program.s
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Architectural verification firmware for Single-Cycle execution
#              Tests arithmetic, memory store/load, loop accumulation, and jumps
# ==============================================================================

0x0000:  00A00093    addi x1, x0, 10
0x0004:  01400113    addi x2, x0, 20
0x0008:  002081B3    add  x3, x1, x2
0x000C:  40110233    sub  x4, x2, x1
0x0010:  00302023    sw   x3, 0(x0)
0x0014:  00400223    sb   x4, 4(x0)
0x0018:  00002283    lw   x5, 0(x0)
0x001C:  00404303    lbu  x6, 4(x0)
0x0020:  00500393    addi x7, x0, 5
0x0024:  00000413    addi x8, x0, 0
0x0028:  00740433    add  x8, x8, x7
0x002C:  FFF38393    addi x7, x7, -1
0x0030:  FE039CE3    bne  x7, x0, -8
0x0034:  00802423    sw   x8, 8(x0)
0x0038:  008004EF    jal  x9, 8
0x003C:  06300513    addi x10, x0, 99
0x0040:  02A00593    addi x11, x0, 42
0x0044:  00000013    nop
0x0048:  00000013    nop
