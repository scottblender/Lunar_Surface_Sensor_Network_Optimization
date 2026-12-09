#requires -Version 5.1
# Exercise the real PowerShell launcher with a native executable instead of MATLAB.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('revised CLPS test ' + [guid]::NewGuid())
$oldTrace = $env:LUNAR_TEST_TRACE
$oldExit = $env:LUNAR_TEST_EXIT
try {
    $batch = Join-Path $testRoot 'scripts/batch'
    $trace = Join-Path $testRoot 'trace'
    New-Item -ItemType Directory -Force -Path $batch,$trace | Out-Null
    foreach ($file in @('run_clps_revised_dem.ps1','run_paper_study.ps1')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot "scripts/batch/$file") -Destination $batch
    }
    $launcher = Join-Path $batch 'run_clps_revised_dem.ps1'
    $dem = Join-Path $testRoot 'Synthetic_Lunar_DEM_CLPS_Revised.mat'
    $anchors = Join-Path $testRoot 'original anchors.csv'
    $dbRoot = Join-Path $testRoot 'database root'
    $out = Join-Path $testRoot 'study root'
    $master = Join-Path $dbRoot 'paper_shared/optimization_database.mat'
    $revised = Join-Path $dbRoot 'clps_revised/optimization_database.mat'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $master) | Out-Null
    [IO.File]::WriteAllText($master,'')
    [IO.File]::WriteAllText($dem,'')
    [IO.File]::WriteAllText($anchors,"SiteId`nIM3`nBGM2`nBGM1")
    $env:LUNAR_TEST_TRACE = $trace
    $env:LUNAR_TEST_EXIT = '0'
    $fakeMatlab = Join-Path $testRoot 'fake_matlab.exe'
    $source = @'
using System;
using System.IO;
public static class FakeMatlab {
    public static int Main(string[] args) {
        int batch = Array.IndexOf(args, "-batch");
        int log = Array.IndexOf(args, "-logfile");
        if (batch < 0 || log < 0 || !args[batch+1].Contains("run_paper_study_entry")) return 99;
        string trace = Environment.GetEnvironmentVariable("LUNAR_TEST_TRACE");
        File.Copy(Environment.GetEnvironmentVariable("LUNAR_PAPER_STUDY_REQUEST"),
            Path.Combine(trace, Directory.GetFiles(trace).Length + ".json"));
        File.WriteAllText(args[log+1], "Mock MATLAB");
        return Int32.Parse(Environment.GetEnvironmentVariable("LUNAR_TEST_EXIT"));
    }
}
'@
    Add-Type -TypeDefinition $source -OutputAssembly $fakeMatlab -OutputType ConsoleApplication
    $parameters = @{
        DemFile=$dem; DatabaseRoot=$dbRoot; OutputDirectory=$out
        OriginalAnchorsFile=$anchors; MatlabExe=$fakeMatlab
    }
    & $launcher @parameters
    & $launcher @parameters -PreflightOnly -UseParallel -MaxWorkers 2
    $requests = @(Get-ChildItem -LiteralPath $trace -Filter '*.json' | Sort-Object Name)
    if ($requests.Count -ne 2) { throw 'Expected one MATLAB process per invocation, not a global build.' }
    foreach ($i in @(0,1)) {
        $request = Get-Content -LiteralPath $requests[$i].FullName -Raw | ConvertFrom-Json
        if ($request.databaseFile -ne $master -or $request.revisedDatabaseFile -ne $revised -or
            $request.revisedDemFile -ne $dem -or $request.outputDirectory -ne $out -or
            $request.originalAnchorsFile -ne $anchors -or $request.validateOnly -ne ($i -eq 1) -or
            $request.useParallel -ne ($i -eq 1) -or $request.maxWorkers -ne 2 -or $request.finalizeOnly) {
            throw 'Incorrect revised study request.'
        }
    }
    $env:LUNAR_TEST_EXIT = '7'
    $caught = ''
    try { & $launcher @parameters } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*exit 7*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 3) {
        throw "Failed MATLAB process did not abort: $caught"
    }
    $parameters.DemFile = Join-Path $testRoot 'missing.mat'
    $caught = ''
    try { & $launcher @parameters } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*DEM not found*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 3) {
        throw "Missing DEM did not abort: $caught"
    }
    # The default output must be the original study directory; MATLAB namespaces revised outputs.
    $env:LUNAR_TEST_EXIT = '0'
    $defaultStudy = Join-Path $testRoot 'results/paper_study_global_25_100_no_surrogate'
    $defaultMaster = Join-Path $testRoot 'results/paper_domains_parallel_v1/paper_shared/optimization_database.mat'
    $defaultDem = Join-Path $testRoot 'data/Synthetic_Lunar_DEM_CLPS_Revised.mat'
    foreach ($path in @($defaultMaster,$defaultDem,(Join-Path $defaultStudy 'clps_neighborhood_anchors.csv'))) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
        [IO.File]::WriteAllText($path,'')
    }
    & $launcher -MatlabExe $fakeMatlab -FinalizeOnly
    $request = Get-Content -LiteralPath (Join-Path $trace '3.json') -Raw | ConvertFrom-Json
    if ($request.outputDirectory -ne $defaultStudy -or
        $request.databaseFile -ne $defaultMaster -or
        $request.originalAnchorsFile -ne (Join-Path $defaultStudy 'clps_neighborhood_anchors.csv') -or
        $request.useParallel -or $request.maxWorkers -ne 2 -or !$request.finalizeOnly) {
        throw 'Default revised study did not target the original study directory.'
    }
    $lola = Join-Path $testRoot 'data/Full_Resolution_DEM.mat'
    [IO.File]::WriteAllText($lola,'')
    & $launcher -MatlabExe $fakeMatlab -FullTerrain -PreflightOnly
    $request = Get-Content -LiteralPath (Join-Path $trace '4.json') -Raw | ConvertFrom-Json
    if (!$request.fullTerrain -or !$request.validateOnly -or
        $request.revisedDemFile -ne $lola -or
        $request.revisedDatabaseFile -ne (Join-Path $testRoot 'results/paper_domains_parallel_v1/clps_lola/optimization_database.mat') -or
        $request.outputDirectory -ne (Join-Path $testRoot 'results/paper_study_clps_lola') -or
        $request.databaseFile -ne $defaultMaster) {
        throw 'Full terrain request must use LOLA and separate revision paths.'
    }
    Write-Host 'PASS: source master reuse, revised paths, full terrain, preflight and fail-fast behavior.'
}
finally {
    $env:LUNAR_TEST_TRACE = $oldTrace
    $env:LUNAR_TEST_EXIT = $oldExit
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
