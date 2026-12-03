#requires -Version 5.1
# Rebuild the shared database with the revised DEM, then run only CLPS.
[CmdletBinding()]
param(
    [string]$DemFile = 'data/Synthetic_Lunar_DEM_CLPS_Revised.mat',
    [string]$DatabaseRoot = 'results/paper_domains_clps_revised',
    [string]$OutputDirectory = 'results/paper_study_clps_revised',
    [string]$OriginalAnchorsFile = 'results/paper_study_global_25_100_no_surrogate/clps_neighborhood_anchors.csv',
    [string]$MatlabExe = 'matlab',
    [switch]$PreflightOnly
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).ProviderPath
function Resolve-RepoPath([string]$Value) {
    if ([IO.Path]::IsPathRooted($Value)) { return [IO.Path]::GetFullPath($Value) }
    return [IO.Path]::GetFullPath((Join-Path $repoRoot $Value))
}
$demPath = Resolve-RepoPath $DemFile
$anchorsPath = Resolve-RepoPath $OriginalAnchorsFile
$dbRoot = Resolve-RepoPath $DatabaseRoot
$outPath = Resolve-RepoPath $OutputDirectory
if (!(Test-Path -LiteralPath $demPath -PathType Leaf)) { throw "DEM not found: $demPath" }
if (!(Test-Path -LiteralPath $anchorsPath -PathType Leaf)) { throw "Original CLPS anchors not found: $anchorsPath" }

# Reuse production database preflight/build, request files, logging and error handling.
& (Join-Path $PSScriptRoot 'build_domain_databases.ps1') -Domains paper_shared `
    -DemFile $demPath -OutputRoot $dbRoot -MatlabExe $MatlabExe -PreflightOnly:$PreflightOnly
if ($PreflightOnly) { return }

# A fresh MATLAB process releases build memory before GPU optimization.
& (Join-Path $PSScriptRoot 'run_paper_study.ps1') `
    -DatabaseFile (Join-Path $dbRoot 'paper_shared/optimization_database.mat') `
    -OutputDirectory $outPath -MatlabExe $MatlabExe -OriginalAnchorsFile $anchorsPath
