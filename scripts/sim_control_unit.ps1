# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_control_unit.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for Control Unit test
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== Compiling ARES-32 Control Unit with Icarus Verilog ===" -ForegroundColor Cyan

$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[ERROR] iverilog not found in system PATH." -ForegroundColor Red
    Write-Host "Install Icarus Verilog using:" -ForegroundColor Yellow
    Write-Host "  winget install -e --id IcarusVerilog.IcarusVerilog" -ForegroundColor Yellow
    exit 1
}

$sources = @(
    "rtl/core/ares_pkg.sv",
    "rtl/decoder/ares_control_unit.sv",
    "tb/unit/ares_control_unit_tb.sv"
)

iverilog -g2012 -o control_unit_sim.vvp $sources
Write-Host "=== Running Simulation with vvp ===" -ForegroundColor Cyan
vvp control_unit_sim.vvp

if (Test-Path "ares_control_unit_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_control_unit_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_control_unit_tb.vcd" -ForegroundColor Cyan
}
