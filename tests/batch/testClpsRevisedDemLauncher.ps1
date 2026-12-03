#requires -Version 5.1
# Exercise the real launchers with a native executable instead of MATLAB.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('revised CLPS test ' + [guid]::NewGuid())
$oldTrace = $env:LUNAR_TEST_TRACE
$oldMaster = $env:LUNAR_TEST_MASTER
$oldExit = $env:LUNAR_TEST_EXIT
try {
    $batch = Join-Path $testRoot 'scripts/batch'
    $trace = Join-Path $testRoot 'trace'
    New-Item -ItemType Directory -Force -Path $batch,$trace | Out-Null
    foreach ($file in @('run_clps_revised_dem.ps1','build_domain_databases.ps1','run_paper_study.ps1')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot "scripts/batch/$file") -Destination $batch
    }
    $launcher = Join-Path $batch 'run_clps_revised_dem.ps1'
    $dem = Join-Path $testRoot 'Synthetic_Lunar_DEM_CLPS_Revised.mat'
    $anchors = Join-Path $testRoot 'original anchors.csv'
    $dbRoot = Join-Path $testRoot 'database root'
    $out = Join-Path $testRoot 'study root'
    $master = Join-Path $dbRoot 'paper_shared/optimization_database.mat'
    [IO.File]::WriteAllText($dem,'')
    [IO.File]::WriteAllText($anchors,"SiteId`nIM3`nBGM2`nBGM1")
    $env:LUNAR_TEST_TRACE = $trace
    $env:LUNAR_TEST_MASTER = $master
    $env:LUNAR_TEST_EXIT = '0'
    $fakeMatlab = Join-Path $testRoot 'fake_matlab.exe'
    $source = @'
using System;
using System.IO;
public static class FakeMatlab {
    public static int Main(string[] args) {
        int batch = Array.IndexOf(args, "-batch");
        int log = Array.IndexOf(args, "-logfile");
        if (batch < 0 || log < 0) return 99;
        bool build = args[batch+1].Contains("run_domain_database_entry");
        string request = Environment.GetEnvironmentVariable(build ? "LUNAR_DB_REQUEST" : "LUNAR_PAPER_STUDY_REQUEST");
        string trace = Environment.GetEnvironmentVariable("LUNAR_TEST_TRACE");
        File.Copy(request, Path.Combine(trace, Directory.GetFiles(trace).Length + ".json"));
        File.WriteAllText(args[log+1], "Mock MATLAB");
        int code = Int32.Parse(Environment.GetEnvironmentVariable("LUNAR_TEST_EXIT"));
        if (code == 0 && build && request.EndsWith(".build.request.json")) {
            string master = Environment.GetEnvironmentVariable("LUNAR_TEST_MASTER");
            Directory.CreateDirectory(Path.GetDirectoryName(master));
            File.WriteAllText(master, "");
        }
        return code;
    }
}
'@
    Add-Type -TypeDefinition $source -OutputAssembly $fakeMatlab -OutputType ConsoleApplication
    $parameters = @{
        DemFile=$dem; DatabaseRoot=$dbRoot; OutputDirectory=$out
        OriginalAnchorsFile=$anchors; MatlabExe=$fakeMatlab
    }
    & $launcher @parameters
    $requests = @(Get-ChildItem -LiteralPath $trace -Filter '*.json' | Sort-Object Name)
    if ($requests.Count -ne 3) { throw 'Expected preflight, build and study.' }
    foreach ($i in @(0,1)) {
        $request = Get-Content -LiteralPath $requests[$i].FullName -Raw | ConvertFrom-Json
        if ($request.domain -ne 'paper_shared' -or $request.options.demFile -ne $dem -or
            $request.options.outputRoot -ne $dbRoot -or $request.options.preflightOnly -ne ($i -eq 0)) {
            throw 'Incorrect database request.'
        }
    }
    $request = Get-Content -LiteralPath $requests[2].FullName -Raw | ConvertFrom-Json
    if ($request.databaseFile -ne $master -or $request.outputDirectory -ne $out -or
        $request.originalAnchorsFile -ne $anchors) { throw 'Incorrect study request.' }

    & $launcher @parameters -PreflightOnly
    if (@(Get-ChildItem -LiteralPath $trace).Count -ne 4) { throw 'Preflight started later phases.' }
    $env:LUNAR_TEST_EXIT = '7'
    $caught = ''
    try { & $launcher @parameters } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*exit 7*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 5) {
        throw "Failed preflight did not abort: $caught"
    }
    $parameters.DemFile = Join-Path $testRoot 'missing.mat'
    $caught = ''
    try { & $launcher @parameters } catch { $caught = $_.Exception.Message }
    if ($caught -notlike '*DEM not found*' -or @(Get-ChildItem -LiteralPath $trace).Count -ne 5) {
        throw "Missing DEM did not abort: $caught"
    }
    Write-Host 'PASS: revised CLPS launcher routing, preflight and fail-fast behavior.'
}
finally {
    $env:LUNAR_TEST_TRACE = $oldTrace
    $env:LUNAR_TEST_MASTER = $oldMaster
    $env:LUNAR_TEST_EXIT = $oldExit
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
