# Opens the project in the Godot editor.
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = (Get-GodotBin) -replace "_console\.exe$", ".exe"
Start-Process $godot -ArgumentList "--editor", "--path", "`"$ProjectRoot`""
