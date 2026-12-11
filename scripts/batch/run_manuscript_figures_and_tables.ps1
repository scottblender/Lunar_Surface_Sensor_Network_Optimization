#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe='matlab',
    [string]$OutputDirectory='results/overleaf_review'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
Push-Location $root
try {
    $out=[IO.Path]::GetFullPath($OutputDirectory)
    $escaped=$out.Replace("'","''")
    & $MatlabExe -batch "setupProject; runManuscriptFiguresAndTables('$escaped');"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with code $LASTEXITCODE" }
    Write-Host "Review generated figures before submission: $out"
} finally { Pop-Location }
