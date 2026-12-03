#requires -Version 5.1
# Drive the real build/study launchers using a native executable that records
# requests and produces a dummy database manifest after a successful build.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('full revised DEM test ' + [guid]::NewGuid())
$oldTrace = $env:LUNAR_FULL_TEST_TRACE
$oldMaster = $env:LUNAR_FULL_TEST_MASTER
$oldExit = $env:LUNAR_FULL_TEST_EXIT
try {
    $batch = Join-Path $testRoot 'scripts/batch'
    $trace = Join-Path $testRoot 'trace'
    New-Item -ItemType Directory -Force -Path $batch,$trace | Out-Null
    foreach ($file in @('run_full_revised_dem.ps1','build_domain_databases.ps1','run_paper_study.ps1')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot "scripts/batch/$file") -Destination $batch
    }
    $launcher = Join-Path $batch 'run_full_revised_dem.ps1'
    $dem = Join-Path $testRoot 'data/Synthetic_Lunar_DEM_Revised.mat'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dem) | Out-Null
    [IO.File]::WriteAllText($dem,'')
    $dbRoot = Join-Path $testRoot 'results/paper_domains_full_revised'
    $out = Join-Path $testRoot 'results/paper_study_full_revised'
    $master = Join-Path $dbRoot 'paper_shared/optimization_database.mat'
    $env:LUNAR_FULL_TEST_TRACE = $trace
    $env:LUNAR_FULL_TEST_MASTER = $master
    $env:LUNAR_FULL_TEST_EXIT = '0'
    $fake = Join-Path $testRoot 'fake_matlab.exe'
    $source = @'
using System;
using System.IO;
public static class FakeFullMatlab {
    public static int Main(string[] args) {
        int batch = Array.IndexOf(args, "-batch"), log = Array.IndexOf(args, "-logfile");
        if (batch < 0 || log < 0) return 99;
        bool build = args[batch+1].Contains("run_domain_database_entry");
        string request = Environment.GetEnvironmentVariable(build ? "LUNAR_DB_REQUEST" : "LUNAR_PAPER_STUDY_REQUEST");
        string trace = Environment.GetEnvironmentVariable("LUNAR_FULL_TEST_TRACE");
        File.Copy(request, Path.Combine(trace, Directory.GetFiles(trace).Length + ".json"));
        File.WriteAllText(args[log+1], "Mock MATLAB");
        int code = Int32.Parse(Environment.GetEnvironmentVariable("LUNAR_FULL_TEST_EXIT"));
        if (code == 0 && build && request.EndsWith(".build.request.json")) {
            string master = Environment.GetEnvironmentVariable("LUNAR_FULL_TEST_MASTER");
            Directory.CreateDirectory(Path.GetDirectoryName(master));
            File.WriteAllText(master, "");
        }
        return code;
    }
}
'@
    Add-Type -TypeDefinition $source -OutputAssembly $fake -OutputType ConsoleApplication
    function Read-Request([int]$Index) {
        Get-Content -LiteralPath (Join-Path $trace "$Index.json") -Raw | ConvertFrom-Json
    }
    & $launcher -MatlabExe $fake -PreflightOnly -UseParallel -MaxWorkers 3
    if (@(Get-ChildItem -LiteralPath $trace).Count -ne 1 -or (Test-Path -LiteralPath $master)) {
        throw 'Preflight should not build a master or launch optimization.'
    }
    $request = Read-Request 0
    if ($request.options.demFile -ne $dem -or !$request.options.preflightOnly -or
        !$request.options.useParallel -or $request.options.maximumParallelWorkers -ne 3) {
        throw 'Incorrect preflight request.'
    }
    & $launcher -MatlabExe $fake -DatabaseOnly
    if (@(Get-ChildItem -LiteralPath $trace).Count -ne 3 -or !(Test-Path -LiteralPath $master)) {
        throw 'DatabaseOnly should finish the build without optimization.'
    }
    & $launcher -MatlabExe $fake -UseParallel -MaxWorkers 3
    if (@(Get-ChildItem -LiteralPath $trace).Count -ne 6) { throw 'Expected build then study.' }
    foreach ($i in @(3,4)) {
        $request = Read-Request $i
        if ($request.domain -ne 'paper_shared' -or $request.options.demFile -ne $dem -or
            $request.options.outputRoot -ne $dbRoot -or $request.options.spacingKm -ne 15 -or
            $request.options.seed -ne 1000 -or $request.options.jacobianStorage -ne 'on_demand' -or
            !$request.options.useParallel -or $request.options.maximumParallelWorkers -ne 3 -or
            $request.options.preflightOnly -ne ($i -eq 3)) { throw 'Incorrect full-revision build request.' }
    }
    $request = Read-Request 5
    if ($request.databaseFile -ne $master -or $request.expectedDemFile -ne $dem -or
        $request.outputDirectory -ne $out -or $request.validateOnly -or
        $request.PSObject.Properties.Name -contains 'originalAnchorsFile') {
        throw 'Study did not use the new master and full case matrix.'
    }
    $env:LUNAR_FULL_TEST_EXIT = '7'
    $caught = ''
    try { & $launcher -MatlabExe $fake } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*exit 7*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 7) {
        throw "Failed preflight did not abort: $caught"
    }
    $caught = ''
    try { & $launcher -MatlabExe $fake -DemFile 'missing.mat' } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*DEM not found*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 7) {
        throw "Missing DEM did not abort: $caught"
    }
    $caught = ''
    try { & $launcher -MatlabExe $fake -DatabaseRoot 'results/paper_domains_parallel_v1' } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*separate full-revision output root*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 7) {
        throw "Original database root was not protected: $caught"
    }
    # Finish with a successful native invocation: the preceding expected
    # failure leaves LASTEXITCODE nonzero, which the CI shell propagates.
    $env:LUNAR_FULL_TEST_EXIT = '0'
    & $launcher -MatlabExe $fake -PreflightOnly
    if (@(Get-ChildItem -LiteralPath $trace).Count -ne 8 -or $LASTEXITCODE -ne 0) {
        throw 'A successful preflight after failed requests did not recover.'
    }
    Write-Host 'PASS: full DEM build, complete study routing, preflight, isolated outputs and failure recovery.'
}
finally {
    $env:LUNAR_FULL_TEST_TRACE = $oldTrace
    $env:LUNAR_FULL_TEST_MASTER = $oldMaster
    $env:LUNAR_FULL_TEST_EXIT = $oldExit
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
