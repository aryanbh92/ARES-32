# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_regfile.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for Register File test
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== Compiling ARES-32 Register File with Icarus Verilog ===" -ForegroundColor Cyan

$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[ERROR] iverilog not found in system PATH." -ForegroundColor Red
    Write-Host "Install Icarus Verilog using:" -ForegroundColor Yellow
    Write-Host "  winget install -e --id IcarusVerilog.IcarusVerilog" -ForegroundColor Yellow
    exit 1
}

$sources = @(
    "rtl/core/ares_pkg.sv",
    "rtl/register_file/ares_regfile.sv",
    "tb/unit/ares_regfile_tb.sv"
)

iverilog -g2012 -o regfile_sim.vvp $sources
Write-Host "=== Running Simulation with vvp ===" -ForegroundColor Cyan
vvp regfile_sim.vvp

if (Test-Path "ares_regfile_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_regfile_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_regfile_tb.vcd" -ForegroundColor Cyan
}
