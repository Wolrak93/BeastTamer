# Headless AI-vs-AI balance run over the whole roster (tools/balance_sim.gd).
# Usage: ./scripts/balance.ps1 [-Trainer normal] [-Runs 1] [-TeamSize 2] [-Loadouts default|random]
#                              [-Level 0] [-LevelGap 0] [-RandomGenomes]
# -Level 0 = StatConfig.default_level; -LevelGap n puts team 0 n levels above -Level.
# -RandomGenomes gives every beast a random genome and the automatic training of its level.
param(
    [string]$Trainer = "normal",
    [int]$Runs = 1,
    [int]$TeamSize = 2,
    [ValidateSet("default", "random")][string]$Loadouts = "default",
    [int]$Level = 0,
    [int]$LevelGap = 0,
    [switch]$RandomGenomes
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    # --fixed-fps: every frame advances 1/60 s of game time, as fast as the CPU allows.
    & $godot --headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- `
        "--trainer=$Trainer" "--runs=$Runs" "--team-size=$TeamSize" "--loadouts=$Loadouts" `
        "--level=$Level" "--level-gap=$LevelGap" "--random-genomes=$($RandomGenomes.IsPresent)"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
