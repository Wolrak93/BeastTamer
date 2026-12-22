# Headless simulation of breeding lines (tools/breeding_sim.gd): IVs, defects and stat strength per
# generation for siblings, fresh mates and selection by IV (Breeding spec §10 item 6).
# Usage: ./scripts/breeding.ps1 [-Lines 300] [-Generations 12] [-Level 0] [-Seed 1]
# -Level 0 = StatConfig.default_level.
param(
    [int]$Lines = 300,
    [int]$Generations = 12,
    [int]$Level = 0,
    [int]$Seed = 1
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --headless --path . -s res://tools/breeding_sim.gd -- `
        "--lines=$Lines" "--generations=$Generations" "--level=$Level" "--seed=$Seed"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
