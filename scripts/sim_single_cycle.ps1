# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_single_cycle.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for Single-Cycle core
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== 1. Assembling Test Program with Python ===" -ForegroundColor Cyan
python scripts/assembler.py

Write-Host "`n=== 2. Compiling ARES-32 Single-Cycle Core with Icarus Verilog ===" -ForegroundColor Cyan
$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[NOTE] iverilog not found in system PATH." -ForegroundColor Yellow
    Write-Host "Executing Python Golden Simulation instead..." -ForegroundColor Cyan
    python verification/golden_models/single_cycle_sim.py
    exit 0
}

$sources = @(
    "rtl/core/ares_pkg.sv",
    "rtl/core/ares_pc.sv",
    "rtl/core/ares_imem.sv",
    "rtl/core/ares_dmem.sv",
    "rtl/alu/ares_alu.sv",
    "rtl/register_file/ares_regfile.sv",
    "rtl/immediate_generator/ares_imm_gen.sv",
    "rtl/decoder/ares_control_unit.sv",
    "rtl/core/ares_single_cycle_top.sv",
    "tb/integration/ares_single_cycle_tb.sv"
)

iverilog -g2012 -o single_cycle_sim.vvp $sources
Write-Host "=== 3. Running Simulation with vvp ===" -ForegroundColor Cyan
vvp single_cycle_sim.vvp

if (Test-Path "ares_single_cycle_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_single_cycle_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_single_cycle_tb.vcd" -ForegroundColor Cyan
}
