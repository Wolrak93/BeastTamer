# Prints the type tally (tools/type_tally.gd): spread per damage type and creature type
# (Combat model v2 spec §6.4) and how many roster abilities deal each damage type.
# Usage: ./scripts/type_tally.ps1
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --headless --path . -s res://tools/type_tally.gd
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
