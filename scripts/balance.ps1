# Headless AI-vs-AI balance run over the whole roster (tools/balance_sim.gd).
# Usage: ./scripts/balance.ps1 [-Trainer normal] [-Runs 1] [-TeamSize 2] [-Loadouts default|random]
#                              [-Roster species|starters|early|starters-vs-early] [-EarlyLevel 0]
#                              [-Level 0] [-LevelGap 0] [-RandomGenomes]
#                              [-Genomes random|wild|bred|perfect or two: bred,random]
#                              [-Generations 8] [-Litter 2] [-FreshEvery 0] [-Wanted 0]
# -Level 0 = StatConfig.default_level; -LevelGap n puts team 0 n levels above -Level.
# -EarlyLevel n puts the early species at level n (0 = like the others).
# -RandomGenomes gives every beast a random genome and the automatic training of its level.
# -Genomes does the same with a source per team: random (never an ailment), wild, bred or perfect
# (every IV 31). Bred beasts come from lines of -Generations generations with -Litter children each
# and a fresh mate every -FreshEvery generations (0 = siblings only), selected by the IVs of the
# species' -Wanted highest base stats (0 = all nine).
param(
    [string]$Trainer = "normal",
    [int]$Runs = 1,
    [ValidateSet("species", "starters", "early", "starters-vs-early")][string]$Roster = "species",
    [int]$TeamSize = 2,
    [ValidateSet("default", "random")][string]$Loadouts = "default",
    [int]$Level = 0,
    [int]$LevelGap = 0,
    [int]$EarlyLevel = 0,
    [switch]$RandomGenomes,
    [string[]]$Genomes = @("placeholder"),
    [int]$Generations = 8,
    [int]$Litter = 2,
    [int]$FreshEvery = 0,
    [int]$Wanted = 0
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    # --fixed-fps: every frame advances 1/60 s of game time, as fast as the CPU allows.
    & $godot --headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- `
        "--trainer=$Trainer" "--runs=$Runs" "--roster=$Roster" "--team-size=$TeamSize" "--loadouts=$Loadouts" `
        "--level=$Level" "--level-gap=$LevelGap" "--early-level=$EarlyLevel" "--genomes=$($Genomes -join ',')" `
        "--generations=$Generations" "--litter=$Litter" "--fresh-every=$FreshEvery" `
        "--wanted=$Wanted" "--random-genomes=$($RandomGenomes.IsPresent)"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
