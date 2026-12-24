# Opens a playable battle between any beasts (starters, early species or test beasts).
# Usage: ./scripts/starter_battle.ps1 [-Own wirrauge] [-Enemy zweihornwespe] [-Level 5] [-Trainer normal]
# Several beasts per team: -Own wirrauge,irrwisch
param(
    [string[]]$Own = @("wirrauge"),
    [string[]]$Enemy = @("zweihornwespe"),
    [int]$Level = 5,
    [ValidateSet("easy", "normal", "hard")][string]$Trainer = "normal"
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --path . -s res://tools/starter_battle.gd -- `
        "--own=$($Own -join ',')" "--enemy=$($Enemy -join ',')" "--level=$Level" "--trainer=$Trainer"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
