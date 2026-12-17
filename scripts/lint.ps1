# Lints and format-checks all project GDScript (excluding vendored addons).
# Usage: ./scripts/lint.ps1          -> check only
#        ./scripts/lint.ps1 -Fix     -> apply gdformat
param([switch]$Fix)
. (Join-Path $PSScriptRoot "tools.ps1")

$toolDir = Get-GdToolkitDir
Push-Location $ProjectRoot
try {
    # @() forces an array: splatting a single string would pass no arguments and lint everything.
    $files = @(Get-ChildItem -Recurse -Filter "*.gd" -File |
        Where-Object { $_.FullName -notmatch "\\addons\\|\\\.godot\\" } |
        ForEach-Object { Resolve-Path -Relative $_.FullName })
    if ($files.Count -eq 0) { Write-Host "No GDScript files to lint."; exit 0 }

    if ($Fix) { & (Join-Path $toolDir "gdformat.exe") @files }
    else { & (Join-Path $toolDir "gdformat.exe") --check @files }
    $formatExit = $LASTEXITCODE

    & (Join-Path $toolDir "gdlint.exe") @files
    $lintExit = $LASTEXITCODE

    if ($formatExit -ne 0 -or $lintExit -ne 0) { exit 1 }
    exit 0
} finally {
    Pop-Location
}
