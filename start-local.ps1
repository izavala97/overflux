param(
    [switch]$Lan,
    [string]$Godot,
    [string]$Python = 'python'
)

$ErrorActionPreference = 'Stop'
$options = @()
if ($Lan) { $options += '--lan' }
if ($Godot) { $options += @('--godot', $Godot) }
& $Python (Join-Path $PSScriptRoot 'start-local.py') @options
exit $LASTEXITCODE
