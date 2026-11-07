# ==============================================================================
# Project:     ARES-32 Processor Core
# File:        ares_constraints.sdc
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Target:      SkyWater SKY130 Standard Cell Library (130nm)
# Target Clock: 300 MHz (Clock Period = 3.33 ns)
# ==============================================================================

# Define Master Clock (300 MHz)
create_clock -name clk -period 3.33 [get_ports clk]

# Set Clock Uncertainty (Jitter & Skew margin = 150 ps)
set_clock_uncertainty 0.150 [get_clocks clk]

# Set Input Delays (assuming external driver delay = 0.5 ns)
set_input_delay -clock clk 0.50 [get_ports rst_n]

# Set Output Delays (sampling margin = 0.5 ns)
set_output_delay -clock clk 0.50 [get_ports dbg_*]

# Set Maximum Fanout and Transition Limits
set_max_fanout 16 [current_design]
set_max_transition 0.25 [current_design]
