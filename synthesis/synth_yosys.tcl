# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      synth_yosys.tcl
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: ASIC Logic Synthesis Script for ARES-32 5-Stage Pipelined Core
#              Executes AST elaboration, logic optimization, technology mapping,
#              and gate-level netlist generation targeting SkyWater SKY130.
# ==============================================================================

# Read SystemVerilog files with SV2012 support
yosys -import

read_verilog -sv ../rtl/core/ares_pkg.sv
read_verilog -sv ../rtl/core/ares_pc.sv
read_verilog -sv ../rtl/core/ares_imem.sv
read_verilog -sv ../rtl/core/ares_dmem.sv
read_verilog -sv ../rtl/alu/ares_alu.sv
read_verilog -sv ../rtl/register_file/ares_regfile.sv
read_verilog -sv ../rtl/immediate_generator/ares_imm_gen.sv
read_verilog -sv ../rtl/decoder/ares_control_unit.sv
read_verilog -sv ../rtl/pipeline/ares_pipe_if_id.sv
read_verilog -sv ../rtl/pipeline/ares_pipe_id_ex.sv
read_verilog -sv ../rtl/pipeline/ares_pipe_ex_mem.sv
read_verilog -sv ../rtl/pipeline/ares_pipe_mem_wb.sv
read_verilog -sv ../rtl/hazards/ares_forwarding_unit.sv
read_verilog -sv ../rtl/hazards/ares_hazard_unit.sv
read_verilog -sv ../rtl/core/ares_pipeline_top.sv

# Elaborate design hierarchy
hierarchy -check -top ares_pipeline_top

# High-level synthesis and optimization passes
proc
opt
fsm
opt
memory -nomap
opt

# Convert datapath to gate-level primitives
techmap
opt

# Clean up redundant nodes
clean

# Print gate-count statistics
stat

# Write synthesized gate-level Verilog netlist
write_verilog -noattr ares_pipeline_netlist.v
