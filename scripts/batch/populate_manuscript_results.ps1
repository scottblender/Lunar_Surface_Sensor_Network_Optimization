#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$MatlabExe = 'matlab',
    [string]$OutputDirectory = 'results/manuscript_assets',
    [string]$ManuscriptFile = ''
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
if ($ManuscriptFile) {
    $source=(Resolve-Path -LiteralPath $ManuscriptFile).ProviderPath
    $draft=[IO.File]::ReadAllText($source)
}
Push-Location $root
try {
    $out=[IO.Path]::GetFullPath($OutputDirectory)
    $escaped=$out.Replace("'","''")
    & $MatlabExe -batch "setupProject; populateManuscriptResults(OutputDirectory='$escaped');"
    if ($LASTEXITCODE -ne 0) { throw "MATLAB exited with code $LASTEXITCODE" }
    if ($ManuscriptFile) {
        $sections=[ordered]@{
            'subsec:clps_performance'='clps_fixed_section.tex'
            'subsec:domain_comparison'='domain_comparison_section.tex'
            'subsec:global_network_comparison'='global_network_section.tex'
            'subsec:postprocessed_performance'='postprocessed_section.tex'
        }
        foreach ($label in $sections.Keys) {
            $marker='\label{'+$label+'}'
            $insert='\input{results/'+$sections[$label]+'}'
            if (!$draft.Contains($marker)) { throw "Missing manuscript section: $label" }
            if (!$draft.Contains($insert)) {
                $draft=$draft.Replace($marker,$marker+[Environment]::NewLine+$insert)
            }
        }
        # Copy pre-existing schematic figures / bibliography from the manuscript folder when available.
        $sourceDir=Split-Path -Parent $source
        foreach ($name in @('reference_frame_moon_centered.eps','reference_frame_sensor_centered.eps',
            'design_rso_family_mcrf_3d.eps','LOLA_Global_DEM.eps','Synthetic_Lunar_DEM.eps',
            'angles_only_right_ascension_geometry.eps','angles_only_declination_geometry.eps',
            'Exclusion_Constraint_Schematic.eps','sn-bibliography.bib','sn-jnl.cls')) {
            $item=Join-Path $sourceDir $name
            if (Test-Path -LiteralPath $item -PathType Leaf) {
                $target=Join-Path $out $name
                if ([IO.Path]::GetFullPath($target) -ne [IO.Path]::GetFullPath($item)) {
                    Copy-Item -LiteralPath $item -Destination $target -Force
                }
            } else { Write-Warning "Original manuscript support file not found beside source: $name" }
        }
        $dest=Join-Path $out 'Manuscript_Populated.tex'
        if ([IO.Path]::GetFullPath($dest) -eq $source) { throw 'Choose a different output directory; source must remain intact.' }
        [IO.File]::WriteAllText($dest,$draft,[Text.UTF8Encoding]::new($false))
        Write-Host "Populated manuscript: $dest"
    }
    Write-Host "Manuscript figures, LaTeX tables and workbook: $out"
} finally { Pop-Location }
