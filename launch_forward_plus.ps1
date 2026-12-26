param([string]$GodotExecutable)

$ErrorActionPreference = 'Stop'
if (-not $GodotExecutable) {
    $installedGodot = Get-Command godot.exe -ErrorAction SilentlyContinue
    if ($installedGodot) {
        $GodotExecutable = $installedGodot.Source
    } else {
        $downloadFolder = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.8-stable_win64.exe'
        $GodotExecutable = Join-Path $downloadFolder 'Godot_v4.8-stable_win64.exe'
    }
}

$resolved = (Resolve-Path -LiteralPath $GodotExecutable).Path
Start-Process -FilePath $resolved -WorkingDirectory $PSScriptRoot -ArgumentList '--path', '.', '--rendering-method', 'forward_plus'
