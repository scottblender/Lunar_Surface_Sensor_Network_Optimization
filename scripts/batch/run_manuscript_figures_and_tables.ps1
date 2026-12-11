#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe='matlab',
    [string]$OutputDirectory='results/overleaf_upload'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
Push-Location $root
try {
    $out=[IO.Path]::GetFullPath($OutputDirectory)
    $escaped=$out.Replace("'","''")
    & $MatlabExe -batch "setupProject; runManuscriptFiguresAndTables('$escaped');"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with code $LASTEXITCODE" }
    Write-Host "Copy the EPS and TeX files from: $out"
} finally { Pop-Location }
