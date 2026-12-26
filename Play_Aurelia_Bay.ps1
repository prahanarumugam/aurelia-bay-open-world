param([string]$GodotExecutable,[switch]$ForwardPlus)
$ErrorActionPreference = 'Stop'
if (-not $GodotExecutable) {
    $installed = Get-Command godot.exe -ErrorAction SilentlyContinue
    $candidates = @(
        "$env:USERPROFILE\Documents\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe",
        "$env:TEMP\PortMeridianGodot\Godot_v4.8-stable_win64.exe",
        "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe",
        $installed.Source
    )
    $GodotExecutable = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
}
if (-not $GodotExecutable) { throw 'Specify the Godot 4.8 executable with -GodotExecutable.' }
$renderer = if ($ForwardPlus) { 'forward_plus' } else { 'mobile' }
Start-Process -FilePath $GodotExecutable -WorkingDirectory $PSScriptRoot -ArgumentList '--path','.','--rendering-method',$renderer,'res://scenes/main/main.tscn','--','--high' -PassThru
