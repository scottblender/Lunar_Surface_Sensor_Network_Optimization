#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe = 'matlab',
    [string]$OutputDirectory = 'results/continuous_dem_comparison',
    [ValidateRange(1,50)][int]$Runs = 50,
    [ValidateRange(120,18000)][int]$Budget = 18000,
    [switch]$PreflightOnly,
    [switch]$Smoke,
    [switch]$VerifyDiscrete
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
if ($Smoke) {
    $Runs=1; $Budget=120
    if ($OutputDirectory -eq 'results/continuous_dem_comparison') {
        $OutputDirectory='results/continuous_dem_smoke'
    }
}
if ($Budget % 60 -ne 0) { throw 'Budget must be a multiple of 60.' }
$out = $OutputDirectory.Replace("'","''")
$pre = if ($PreflightOnly) {'true'} else {'false'}
Push-Location $root
try {
    if ($VerifyDiscrete -and !$PreflightOnly -and !$Smoke) {
        & $MatlabExe -batch "setupProject; verifyFullResolutionStudy(OutputDirectory='$out/discrete_verification',MakePlots=false);"
        if ($LASTEXITCODE -ne 0) { throw 'Discrete campaign verification failed.' }
    }
    & $MatlabExe -batch "setupProject; runContinuousDemStudy(OutputDirectory='$out',Runs=$Runs,Budget=$Budget,PreflightOnly=$pre);"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with status $LASTEXITCODE" }
} finally { Pop-Location }
