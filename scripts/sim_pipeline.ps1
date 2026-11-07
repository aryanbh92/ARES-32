# ==============================================================================
# Project:     ARES-32 Processor Core
# Script:      sim_pipeline.ps1
# Author:      Aryan (ARES-32 Architecture & Silicon Team)
# Description: Automated compilation and simulation launcher for 5-Stage Pipeline
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location $projectRoot

Write-Host "=== 1. Assembling Pipeline Hazard Test Program with Python ===" -ForegroundColor Cyan
python scripts/pipeline_assembler.py

Write-Host "`n=== 2. Compiling ARES-32 5-Stage Pipelined Core with Icarus Verilog ===" -ForegroundColor Cyan
$iverilogCmd = Get-Command iverilog -ErrorAction SilentlyContinue
if (-not $iverilogCmd) {
    Write-Host "[NOTE] iverilog not found in system PATH." -ForegroundColor Yellow
    Write-Host "Executing Python Golden Pipeline Simulation instead..." -ForegroundColor Cyan
    python verification/golden_models/pipeline_sim.py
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
    "rtl/pipeline/ares_pipe_if_id.sv",
    "rtl/pipeline/ares_pipe_id_ex.sv",
    "rtl/pipeline/ares_pipe_ex_mem.sv",
    "rtl/pipeline/ares_pipe_mem_wb.sv",
    "rtl/hazards/ares_forwarding_unit.sv",
    "rtl/hazards/ares_hazard_unit.sv",
    "rtl/core/ares_pipeline_top.sv",
    "tb/integration/ares_pipeline_tb.sv"
)

iverilog -g2012 -o pipeline_sim.vvp $sources
Write-Host "=== 3. Running Simulation with vvp ===" -ForegroundColor Cyan
vvp pipeline_sim.vvp

if (Test-Path "ares_pipeline_tb.vcd") {
    Write-Host "`n[SUCCESS] Waveform dumped to ares_pipeline_tb.vcd" -ForegroundColor Green
    Write-Host "To view waveforms: gtkwave ares_pipeline_tb.vcd" -ForegroundColor Cyan
}
