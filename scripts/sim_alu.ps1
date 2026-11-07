# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_alu.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for ALU unit test
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== Compiling ARES-32 ALU with Icarus Verilog ===" -ForegroundColor Cyan

$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[ERROR] iverilog not found in system PATH." -ForegroundColor Red
    Write-Host "Install Icarus Verilog using:" -ForegroundColor Yellow
    Write-Host "  winget install -e --id IcarusVerilog.IcarusVerilog" -ForegroundColor Yellow
    Write-Host "or download installer from: https://bleyer.org/icarus/" -ForegroundColor Yellow
    exit 1
}

$sources = @(
    "rtl/core/ares_pkg.sv",
    "rtl/alu/ares_alu.sv",
    "tb/unit/ares_alu_tb.sv"
)

# Compile using SystemVerilog 2012 mode (-g2012)
iverilog -g2012 -o alu_sim.vvp $sources

Write-Host "=== Running Simulation with vvp ===" -ForegroundColor Cyan
vvp alu_sim.vvp

if (Test-Path "ares_alu_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_alu_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_alu_tb.vcd" -ForegroundColor Cyan
}
