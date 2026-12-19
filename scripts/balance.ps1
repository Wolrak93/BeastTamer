# Headless AI-vs-AI balance run over the whole roster (tools/balance_sim.gd).
# Usage: ./scripts/balance.ps1 [-Trainer normal] [-Runs 1] [-TeamSize 2] [-Loadouts default|random]
param(
    [string]$Trainer = "normal",
    [int]$Runs = 1,
    [int]$TeamSize = 2,
    [ValidateSet("default", "random")][string]$Loadouts = "default"
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    # --fixed-fps: every frame advances 1/60 s of game time, as fast as the CPU allows.
    & $godot --headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- `
        "--trainer=$Trainer" "--runs=$Runs" "--team-size=$TeamSize" "--loadouts=$Loadouts"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
