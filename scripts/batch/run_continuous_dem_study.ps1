#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe = 'matlab',
    [string]$OutputDirectory = 'results/continuous_dem_common_prior',
    [ValidateRange(1,50)][int]$Runs = 50,
    [ValidateRange(120,18000)][int]$Budget = 18000,
    [switch]$PreflightOnly,
    [switch]$Smoke,
    [switch]$VerifyDiscrete,
    [ValidateSet('gpu','cpu')][string]$Backend = 'gpu',
    [ValidateRange(1,60)][int]$BatchSize = 60
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
if ($Smoke) {
    $Runs=1; $Budget=120
    if ($OutputDirectory -eq 'results/continuous_dem_common_prior') {
        $OutputDirectory='results/continuous_dem_common_prior_smoke'
    }
}
if ($Budget % 60 -ne 0) { throw 'Budget must be a multiple of 60.' }
$out = $OutputDirectory.Replace("'","''")
$pre = if ($PreflightOnly) {'true'} else {'false'}
Push-Location $root
try {
    if ($VerifyDiscrete -and !$PreflightOnly -and !$Smoke) {
        & $MatlabExe -batch "setupProject; verifyFullResolutionStudy(OutputDirectory='$out/native_discrete_verification',MakePlots=false);"
        if ($LASTEXITCODE -ne 0) { throw 'Discrete campaign verification failed.' }
    }
    & $MatlabExe -batch "setupProject; runContinuousDemStudy(OutputDirectory='$out',Runs=$Runs,Budget=$Budget,PreflightOnly=$pre,Backend='$Backend',BatchSize=$BatchSize);"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with status $LASTEXITCODE" }
} finally { Pop-Location }
