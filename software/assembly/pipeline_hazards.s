# ==============================================================================
# Project:     ARES-32 Processor Core
# Program:     pipeline_hazards.s
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Targeted verification suite for 5-stage microarchitecture hazards
#              Tests RAW forwarding paths, load-use bubbles, and branch flushes
# ==============================================================================

0x0000:  00A00093    addi x1, x0, 10
0x0004:  01400113    addi x2, x0, 20
0x0008:  002081B3    add  x3, x1, x2
0x000C:  00118233    add  x4, x3, x1
0x0010:  403202B3    sub  x5, x4, x3
0x0014:  00402023    sw   x4, 0(x0)
0x0018:  00002303    lw   x6, 0(x0)
0x001C:  001303B3    add  x7, x6, x1
0x0020:  00108663    beq  x1, x1, 12
0x0024:  06300413    addi x8, x0, 99
0x0028:  05800493    addi x9, x0, 88
0x002C:  04D00513    addi x10, x0, 77
0x0030:  008005EF    jal  x11, 8
0x0034:  04200613    addi x12, x0, 66
0x0038:  02A00693    addi x13, x0, 42
0x003C:  00000013    nop
0x0040:  00000013    nop
0x0044:  00000013    nop
0x0048:  00000013    nop
