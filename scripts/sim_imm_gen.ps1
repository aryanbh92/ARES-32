# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_imm_gen.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for ImmGen test
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== Compiling ARES-32 Immediate Generator with Icarus Verilog ===" -ForegroundColor Cyan

$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[ERROR] iverilog not found in system PATH." -ForegroundColor Red
    Write-Host "Install Icarus Verilog using:" -ForegroundColor Yellow
    Write-Host "  winget install -e --id IcarusVerilog.IcarusVerilog" -ForegroundColor Yellow
    exit 1
}

$sources = @(
    "rtl/core/ares_pkg.sv",
    "rtl/immediate_generator/ares_imm_gen.sv",
    "tb/unit/ares_imm_gen_tb.sv"
)

iverilog -g2012 -o imm_gen_sim.vvp $sources
Write-Host "=== Running Simulation with vvp ===" -ForegroundColor Cyan
vvp imm_gen_sim.vvp

if (Test-Path "ares_imm_gen_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_imm_gen_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_imm_gen_tb.vcd" -ForegroundColor Cyan
}
