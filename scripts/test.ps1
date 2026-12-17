# Runs all GUT tests headless. Usage: ./scripts/test.ps1 [extra GUT args, e.g. -gselect=test_type_chart]
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    # Make sure the import cache (.godot/) exists so class_name scripts resolve.
    if (-not (Test-Path ".godot")) { & $godot --headless --path . --import | Out-Null }
    & $godot --headless --path . -s res://addons/gut/gut_cmdln.gd @args
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
