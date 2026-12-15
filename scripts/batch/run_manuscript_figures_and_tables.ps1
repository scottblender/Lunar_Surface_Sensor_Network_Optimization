#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe='matlab',
    [string]$OutputDirectory='results/overleaf_review',
    [switch]$TrackingOnly
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
Push-Location $root
try {
    $out=[IO.Path]::GetFullPath($OutputDirectory)
    $escaped=$out.Replace("'","''")
    $subset=if ($TrackingOnly) { 'tracking' } else { 'all' }
    & $MatlabExe -batch "setupProject; runManuscriptFiguresAndTables('$escaped','$subset');"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with code $LASTEXITCODE" }
    Write-Host "Review generated figures before submission: $out"
} finally { Pop-Location }
