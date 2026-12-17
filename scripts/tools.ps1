# Resolves tool paths for Godot and gdtoolkit.
# Override with the environment variables GODOT_BIN and GDTOOLKIT_DIR if tools live elsewhere.

$ErrorActionPreference = "Stop"

function Get-GodotBin {
    if ($env:GODOT_BIN) { return $env:GODOT_BIN }
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $wingetDir = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    $found = Get-ChildItem $wingetDir -Directory -Filter "GodotEngine.GodotEngine_*" -ErrorAction SilentlyContinue |
        Get-ChildItem -Filter "Godot_v4*_console.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -First 1
    if ($found) { return $found.FullName }
    throw "Godot not found. Install it (winget install GodotEngine.GodotEngine) or set GODOT_BIN."
}

function Get-GdToolkitDir {
    if ($env:GDTOOLKIT_DIR) { return $env:GDTOOLKIT_DIR }
    $cmd = Get-Command gdlint -ErrorAction SilentlyContinue
    if ($cmd) { return Split-Path $cmd.Source }
    $found = Get-ChildItem (Join-Path $env:APPDATA "Python") -Directory -Filter "Python3*" -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName "Scripts" } |
        Where-Object { Test-Path (Join-Path $_ "gdlint.exe") } | Select-Object -First 1
    if ($found) { return $found }
    throw "gdtoolkit not found. Install it (python -m pip install --user 'gdtoolkit==4.*') or set GDTOOLKIT_DIR."
}

$ProjectRoot = Split-Path $PSScriptRoot -Parent
