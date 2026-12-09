#requires -Version 5.1
# Update affected candidates in the existing shared database, then run only CLPS.
[CmdletBinding()]
param(
    [string]$DemFile = 'data/Synthetic_Lunar_DEM_CLPS_Revised.mat',
    [string]$DatabaseRoot = 'results/paper_domains_parallel_v1',
    [string]$OutputDirectory = 'results/paper_study_global_25_100_no_surrogate',
    [string]$OriginalAnchorsFile = 'results/paper_study_global_25_100_no_surrogate/clps_neighborhood_anchors.csv',
    [string]$MatlabExe = 'matlab',
    [switch]$FullTerrain,
    [switch]$PreflightOnly,
    [switch]$FinalizeOnly,
    [switch]$UseParallel,
    [ValidateRange(1,10000)][int]$MaxWorkers = 2
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($PreflightOnly -and $FinalizeOnly) { throw 'Choose PreflightOnly or FinalizeOnly, not both.' }
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).ProviderPath
function Resolve-RepoPath([string]$Value) {
    if ([IO.Path]::IsPathRooted($Value)) { return [IO.Path]::GetFullPath($Value) }
    return [IO.Path]::GetFullPath((Join-Path $repoRoot $Value))
}
$revisionFolder = 'clps_revised'
if ($FullTerrain) {
    if (!$PSBoundParameters.ContainsKey('DemFile')) { $DemFile = 'data/Full_Resolution_DEM.mat' }
    if (!$PSBoundParameters.ContainsKey('OutputDirectory')) { $OutputDirectory = 'results/paper_study_clps_lola' }
    $revisionFolder = 'clps_lola'
    if ((Resolve-RepoPath $OutputDirectory) -eq (Resolve-RepoPath 'results/paper_study_global_25_100_no_surrogate')) {
        throw 'Use a separate output directory for the full-terrain CLPS comparison.'
    }
}
$demPath = Resolve-RepoPath $DemFile
$anchorsPath = Resolve-RepoPath $OriginalAnchorsFile
$dbRoot = Resolve-RepoPath $DatabaseRoot
$outPath = Resolve-RepoPath $OutputDirectory
if (!(Test-Path -LiteralPath $demPath -PathType Leaf)) { throw "DEM not found: $demPath" }
if (!(Test-Path -LiteralPath $anchorsPath -PathType Leaf)) { throw "Original CLPS anchors not found: $anchorsPath" }

# Reuse the paper master and write only the revised manifest/chunks beside its views.
& (Join-Path $PSScriptRoot 'run_paper_study.ps1') `
    -DatabaseFile (Join-Path $dbRoot 'paper_shared/optimization_database.mat') `
    -RevisedDatabaseFile (Join-Path $dbRoot "$revisionFolder/optimization_database.mat") `
    -RevisedDemFile $demPath -OutputDirectory $outPath -MatlabExe $MatlabExe `
    -OriginalAnchorsFile $anchorsPath -ValidateOnly:$PreflightOnly `
    -UseParallel:$UseParallel -MaxWorkers $MaxWorkers -FinalizeOnly:$FinalizeOnly -FullTerrain:$FullTerrain
