#requires -Version 5.1
# Rebuild the entire paper master using the globally revised DEM, then run all paper cases.
[CmdletBinding()]
param(
    [string]$DemFile = 'data/Synthetic_Lunar_DEM_Revised.mat',
    [string]$DatabaseRoot = 'results/paper_domains_full_revised',
    [string]$OutputDirectory = 'results/paper_study_full_revised',
    [string]$MatlabExe = 'matlab',
    [switch]$PreflightOnly,
    [switch]$DatabaseOnly,
    [switch]$UseParallel,
    [ValidateRange(1,10000)][int]$MaxWorkers = 2
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($PreflightOnly -and $DatabaseOnly) { throw 'Choose PreflightOnly or DatabaseOnly, not both.' }
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).ProviderPath
function Resolve-RepoPath([string]$Value) {
    if ([IO.Path]::IsPathRooted($Value)) { return [IO.Path]::GetFullPath($Value) }
    return [IO.Path]::GetFullPath((Join-Path $repoRoot $Value))
}
$demPath = Resolve-RepoPath $DemFile
$dbRoot = Resolve-RepoPath $DatabaseRoot
$outPath = Resolve-RepoPath $OutputDirectory
if (!(Test-Path -LiteralPath $demPath -PathType Leaf)) { throw "DEM not found: $demPath" }
if ($dbRoot -eq $outPath) { throw 'Use distinct database and study output directories.' }
# Do not point the full-revision launcher at the standard original database or study roots.
foreach ($original in @('results/paper_domains','results/paper_domains_parallel_v1','results/paper_study_global_25_100_no_surrogate')) {
    $originalPath = Resolve-RepoPath $original
    if ($dbRoot -eq $originalPath -or $outPath -eq $originalPath) {
        throw "Use a separate full-revision output root, not $originalPath."
    }
}

# Fresh MATLAB processes and existing immutable build guards provide safe resume.
& (Join-Path $PSScriptRoot 'build_domain_databases.ps1') -Domains paper_shared `
    -DemFile $demPath -OutputRoot $dbRoot -MatlabExe $MatlabExe `
    -UseParallel:$UseParallel -MaxWorkers $MaxWorkers -PreflightOnly:$PreflightOnly
if ($PreflightOnly -or $DatabaseOnly) { return }

# No CLPS-only override: use the complete production case matrix.
& (Join-Path $PSScriptRoot 'run_paper_study.ps1') `
    -DatabaseFile (Join-Path $dbRoot 'paper_shared/optimization_database.mat') `
    -ExpectedDemFile $demPath -OutputDirectory $outPath -MatlabExe $MatlabExe
