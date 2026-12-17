# Runs all GUT tests headless. Usage: ./scripts/test.ps1 [extra GUT args, e.g. -gselect=test_type_chart]
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    # Refresh the import cache (.godot/) so newly added class_name scripts and resources resolve.
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --headless --path . -s res://addons/gut/gut_cmdln.gd @args
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
