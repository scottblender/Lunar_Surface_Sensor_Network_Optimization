# Lunar Surface Sensor Network Optimization

For observer polar plots and boxplots across FE budgets (Study 1) or independent
run counts (Study 2), see [observer-location plotting](docs/ga_observer_location_plot.md).

For the experimental GPU information objective and a paired CPU/GPU benchmark
(3 global observers, 6000 requested FE, 20 independent runs per backend), see
[GPU benchmark instructions](docs/gpu_ga_benchmark.md).

For the three-observer global GA location-repeatability sweep, see the
[PowerShell interface](docs/ga_convergence_powershell_contract.md) and
[Ava's launcher assignment](docs/ava_ga_powershell_instructions.md). The MATLAB
backend is provided; Ava implements the PowerShell launcher. The sweep creates
saved observer coordinates, FE counts and independent-run summaries for later plotting.

MATLAB study workflow for information-gain-only selection of lunar surface
sensor networks. All cases use the same frozen two-body population, prior,
measurement model, terrain/bright-body visibility gates and physical candidate
IDs. Coverage, noisy EKF RMSE and uncertainty are evaluated after selection.
No selected network receives local refinement.

## One physical dataset, three paper cases

The production entry point builds `paper_shared`: a global discrete grid plus
exact CLPS anchors. Each physical location is precomputed once. Three small
views reference the same immutable chunks:

| View | Candidate set and selection |
| --- | --- |
| `clps_fixed` | Exact active anchor coordinates; greedy three-sensor selection using an explicit nearside/farside stage order |
| `clps` | Master candidates within 100 km spherical surface distance of active anchors; three sensors assigned to distinct anchors |
| `global` | Every master candidate, reused for every requested network size and uniform random-network comparisons |

The master grid is augmented by the exact anchors, including the two polar
proxies being compared. Both remain part of the global discrete population.
Zero-visibility candidates are retained; the random baseline is not conditioned
on passing a visibility threshold. Changing network size does not rebuild data.
Overlapping circles retain all memberships; bipartite matching checks whether
selected sensors can be assigned to distinct anchors. The 100-km domains are
masks of this grid, not separately sampled rings or continuous placement.

## CLPS anchors and the polar assumption

`config/paper_clps_sites.csv` is the sourced paper-study anchor list. It includes
IM-3/Reiner Gamma, Blue Ghost 1, the published Blue Ghost 2/LuSEE-Night planned
farside coordinate, and the selected Blue Ghost 3/Lunar-VISE ellipse center.
It mixes actual and planned coordinates explicitly; this is a hypothetical sensor
study, not a claim of available operational hardware. The old mission registry
`config/clps_sites.csv` is retained for historical workflows and tests.

At the user's direction, two approximate regional proxies are included for the
southern anchor: near Mons Mouton (-84 deg, 37 deg E) and near Schrodinger Basin
(-75 deg, 132 deg E). They are not mission landing coordinates. After building
visibility, `derivePaperDomains` selects the proxy with the larger total number
of accepted sensor-object-epochs at the anchor, using identical targets, times,
terrain and bright-body gates. A tie uses CSV order (Mons Mouton first). The
other proxy is excluded from the active CLPS circles/fixed-anchor set. The
comparison and active coordinates are saved. Selection depends on the supplied
DEM and frozen target population; neither feature is asserted universally best.

The default fixed order is nearside, farside, nearside. The winning polar proxy
is an eligible active anchor; the greedy selector may omit it from its best
three-sensor network. Adjust the explicit stage order to compare other side
sequences. Sequential selection is not a joint global-optimality guarantee.

## Build once

Supply your local global DEM; no production terrain database is distributed.
From the repository root:

```powershell
./scripts/batch/build_domain_databases.ps1 -PlanOnly
./scripts/batch/build_domain_databases.ps1 -DemFile data/Full_Resolution_DEM.mat `
  -OutputRoot results/paper_domains -PreflightOnly
./scripts/batch/build_domain_databases.ps1 -DemFile data/Full_Resolution_DEM.mat `
  -OutputRoot results/paper_domains
```

The master is `results/paper_domains/paper_shared/optimization_database.mat`.
CLPS and global view manifests appear beside its folder. A real build uses the
existing three-day, 432-epoch, 20-object configuration and IOD calibration.
Preflight checks DEM coverage/resolution before building. Chunk construction is
bounded and resumable; code/input changes require a new output root. Candidate
flatness and installation feasibility are not certified by this workflow.

## Run the complete study

From PowerShell:

```powershell
./scripts/batch/run_paper_study.ps1 -ValidateOnly
./scripts/batch/run_paper_study.ps1
```

The launcher finds a unique `paper_shared/optimization_database.mat` under
`results`. Use `-DatabaseFile` if there are multiple masters or yours is
outside that directory. Paths supplied to the launcher can be relative to
the repository root. The default output directory is
`results/paper_study_global_25_100_no_surrogate`, and logs are in
`results/paper_study_logs`. The console and `sequential_stages.csv` show the
three sequential selections and their scores.

From MATLAB:

```matlab
setupProject;
config = paperStudyConfiguration( ...
    "results/paper_domains/paper_shared/optimization_database.mat", ...
    "results/paper_study_global_25_100_no_surrogate");
% Preflight the production case plan without creating output files.
config.validateOnly = true;
plan = runRevisedPaperStudy(config);

% Use the same configuration to start or resume the campaign.
config.validateOnly = false;
study = runRevisedPaperStudy(config);
```

Production defaults use the GPU, 50 paired seeds (1000--1049), 18,000
requested evaluations per run, and a population/swarm size of 60 where
applicable. GA, PSO, and ABC dispatch batches to the GPU.
Set `config.objectiveBackend = "cpu"` for a CPU-only test.

The fixed CLPS case scores each eligible addition at each sequential stage
(nearside, farside, nearside by default). The three stochastic solvers run
joint three-observer CLPS neighborhood searches restricted to the 100-km disks
around the three sequentially selected sites, with one observer assigned
to each selected anchor. They also run joint global searches
at 3, 5, 7, 10, 25, and 100 observers, for 21 optimized cases and 1,050 solver runs.
`case_plan.csv` records the matrix. Reuse the same output directory and
settings to resume completed runs and cases. Remove a stale `study.lock`
only after verifying that the MATLAB process has exited.

The driver then evaluates every selected
network with the global view and verifies objective equality. Random networks
are uniform subsets of the same global candidates, evaluated with that exact
information objective. The same saved random samples are reused across cases
of the same size. Seeds and complete sampled physical IDs are recorded.

The report compares negative information gain (lower is better), saves the number
of random networks strictly better than the selected network and the fraction
no better, and exports box-and-whisker plots with selected run objectives.
This is empirical evidence relative to sampled networks, not proof of optimality.

Coverage and noisy EKF errors/3-sigma uncertainty are then saved for each selected
network. Measurement-noise streams are keyed by physical candidate and object,
so views reuse the same noise without allocating noise for the entire global
grid. The policy is versioned in validation output and differs from historical
noise draws. Estimation does not change the selected network.

## Compare the revised CLPS DEM

Place `Synthetic_Lunar_DEM_CLPS_Revised.mat` in `data/` and run from PowerShell
(with MATLAB on PATH):

```powershell
./scripts/batch/run_clps_revised_dem.ps1
```

The launcher reads the original study's `clps_neighborhood_anchors.csv` and
holds those three SiteIds fixed, including the original polar proxy if used.
It indexes the existing `results/paper_domains_parallel_v1/paper_shared`
master without rebuilding it. The same candidate IDs, coordinates, frozen
population, prior and tracking histories are retained. Only candidates inside
the 100-km revised disks or whose existing terrain-horizon search footprint
can intersect them are recomputed. On-demand Jacobians use updated elevations.
The revised DEM must be a workflow-compatible global raster/interpolant
with changes confined to the selected disks. The existing global benchmark
uses the revised affected candidates and the untouched original candidates.

The revised manifest and copy-on-write affected chunks are saved in
`results/paper_domains_parallel_v1/clps_revised`. All other chunks remain
referenced from the original master. The three revised optimizer cases are
written directly alongside the original cases in
`results/paper_study_global_25_100_no_surrogate` as
`clps_revised_n3_ga`, `clps_revised_n3_pso` and `clps_revised_n3_abc`. No fixed-site or global optimization case is
rerun. Top-level revised artifacts, including `clps_revised_study.mat`,
`clps_revised_case_plan.csv`, and `clps_revised_study_summary.csv`, are
namespaced so original outputs remain untouched. The three neighborhood
searches use 50 seeds each, 18,000 requested FE, and GPU objective.
Compare matching CLPS rows of the original and revised summaries and
the per-case `independent_runs.csv` files. Reuse the same directory to resume.
An interrupted former four-solver revised campaign can be finalized without
rerunning completed optimizers using:

```powershell
./scripts/batch/run_clps_revised_dem.ps1 -FinalizeOnly
```

This verifies 150 seed checkpoints and case artifacts, repairs missing
post-processing from saved runs, and writes the three-case final summary.
It refuses to launch missing optimizer runs; omit `-FinalizeOnly` to resume
them. The obsolete `clps_revised_n3_surrogate` folder is not reused or
automatically removed.
For revised location plots, call
`plotPaperStudyLocations("results/paper_study_global_25_100_no_surrogate","",true)`.

Override paths by name if needed (repository-relative or absolute):

```powershell
./scripts/batch/run_clps_revised_dem.ps1 `
  -DemFile data/Synthetic_Lunar_DEM_CLPS_Revised.mat `
  -DatabaseRoot results/paper_domains_parallel_v1 `
  -OutputDirectory results/paper_study_global_25_100_no_surrogate `
  -OriginalAnchorsFile results/paper_study_global_25_100_no_surrogate/clps_neighborhood_anchors.csv
```

Use `-PreflightOnly` to validate the revised DEM and indexed footprint without writing a revised database or optimizing,
or `-MatlabExe` to specify a different MATLAB executable. For a bounded
parallel terrain and visibility update (requires Parallel Computing Toolbox):

```powershell
./scripts/batch/run_clps_revised_dem.ps1 -UseParallel -MaxWorkers 2
```

Each process updates a different copy-on-write chunk. The launcher closes
the pool it creates before GPU optimization. Leave `-UseParallel` off for
serial updates, or reduce the worker count if system RAM is limited.
The original study's saved outputs remain readable, but its resume guard
rejects source changes just as before. Do not resume the original campaign
under the revised source if you need its exact original implementation.

## Plot final sensor locations by case

```matlab
setupProject;
summary = plotPaperStudyLocations("results/paper_study_global_25_100_no_surrogate");
disp(summary)
```

The function writes `paper_case_polar_locations.png` and
`paper_case_polar_locations.pdf` in the completed study directory. Each case
has south and north polar panels. Blue points show final sensor locations
from all saved runs, and red stars mark the selected network. The fixed-site
case shows its deterministic selection. An optional second argument supplies
the DEM path if the saved DEM path is unavailable.

## Outputs and requirements

The study folder contains `study.mat`, `study_summary.csv`,
`polar_visibility_comparison.csv`, `active_clps_anchors.csv`, and PNG/PDF global
comparison plots. Each case contains its manifest, selected physical IDs and
coordinates, sampled networks/objectives, full EKF results, and optimizer records
where applicable. `study.status` is complete only after all requested cases,
post-processing and enabled plots succeed.

GA/PSO/SURROGATE require Global Optimization Toolbox. Serial ABC does not.
Parallel search requires Parallel Computing Toolbox. Building IOD priors requires
Optimization Toolbox. Boxchart exports use MATLAB graphics.

```matlab
addpath("tests");
results = runSmokeTests;
```

The smoke suite includes a small chunked two-body fixture that runs all three
cases, real information evaluation, random sampling, noisy EKFs, saved tables and
PNG/PDF exports. This tests the pipeline; it is not a production terrain study.
See [test guide](tests/README.md), [database details](docs/domain_databases.md),
[optimizer contract](docs/optimizer_adapter_guide.md), and
[historical inventory](archive/README.md). Legacy low-level domain builders remain
for recovery; the paper launcher defaults to the shared master. Archive files
stay off the MATLAB path.

## CLPS terrain-fidelity manuscript assets

After both CLPS campaigns have completed, run from the MATLAB Command Window:

```matlab
setupProject;
report = postprocessClpsTerrainManuscript;
```

Outputs are in `results/paper_study_global_25_100_no_surrogate/clps_manuscript`.
The analysis reads the two saved studies and indexed databases without rerunning
an optimizer or modifying study outputs. It exports EPS figures for `dem_comparison`, `rso_measurement_screening`,
`optimizer_convergence`, `horizon_profiles` and `observer_location_comparison`.
All numerical data are in `clps_manuscript.xlsx`, with booktabs LaTeX table
fragments for the manuscript. Optimizer and tracking statistics share
`optimizer_tracking_performance.tex`; the polar observer-location plot
replaces the separate cross-score and placement tables. The internal report
still provides the cross-score and displacement diagnostics. Horizon panels and
tables identify the assigned CLPS search region (not the candidate index),
using the same original observer coordinates for both DEMs. The workbook
retains the site-to-candidate mapping; map legends identify anchor centers
and terrain-specific selected networks.

To remove previously generated manuscript files (including the older CSV,
PDF and PNG exports) before regeneration, use:

```matlab
report = postprocessClpsTerrainManuscript(ClearGenerated=true);
```

This deletes only recognized manuscript asset filenames, not the output
directory itself, study checkpoints, databases, or unrelated files.

The screening network is the lowest-cost original three-observer network
(ties in GA/PSO/ABC order), evaluated at identical sites, nominal trajectories
and epochs on both DEMs. The map marks the old best network with circles and
the revised best network with triangles. Screening percentages use all
sensor–epoch opportunities per RSO; categories are evaluated in elevation,
terrain, then celestial order. The convergence plots show median and IQR at
common FE counts only when every paired run has a feasible incumbent at that
count. Cross-scoring uses stable physical candidate IDs, and shifts are matched
by assigned CLPS anchor. Costs are joint network costs, not per-site costs.
The polar plot uses a common synthetic grayscale backdrop and distinguishes
all final run locations from the best network for each terrain.
The plots use short scenario labels, consistent fonts and shared paired
terrain scales; use the manuscript's captions and source-product citations.

## Globally revised DEM: complete paper study

For a DEM revised across the entire lunar surface, place
`Synthetic_Lunar_DEM_Revised.mat` in `data/` and run:

```powershell
./scripts/batch/run_full_revised_dem.ps1 -PreflightOnly -UseParallel -MaxWorkers 2
./scripts/batch/run_full_revised_dem.ps1 -UseParallel -MaxWorkers 2
```

This uses the full-domain builder, not the local CLPS copy-on-write updater.
It computes candidate elevations, terrain horizons and observation gates for
every candidate using the new DEM, and writes an independent shared master
and views under `results/paper_domains_full_revised`. It then runs the
ordinary paper campaign using that explicitly identified master, GPU
on-demand Jacobians, GA/PSO/ABC, the fixed-site sequential reference, the
three-observer 100-km CLPS searches and global sizes 3, 5, 7, 10, 25 and 100.
The 21 stochastic cases use 50 seeds each, 18,000 requested FE per run.
The study and its checkpoints are saved separately in
`results/paper_study_full_revised`.

Use `-DatabaseOnly` to stop after database construction. Repeat the full
command with the same builder parameters and output roots to resume. The
builder retains its existing immutable-input and completion guards.
For a stand-alone full-case plan after database construction:

```powershell
./scripts/batch/run_paper_study.ps1 -ValidateOnly `
  -DatabaseFile results/paper_domains_full_revised/paper_shared/optimization_database.mat `
  -ExpectedDemFile data/Synthetic_Lunar_DEM_Revised.mat `
  -OutputDirectory results/paper_study_full_revised
```

The new full build uses the same population seed and default search settings as
the original workflow, but recalibrates the terrain-screened IOD prior and
reselects the polar proxy and sequential CLPS centers on the new terrain.
Thus it is an end-to-end study rerun, not a strict fixed-prior/fixed-anchor
terrain-only sensitivity experiment. Native DEM sampling and 15-km observer
candidate spacing remain distinct; interpolation alone cannot restore terrain
information. The original and local-revision outputs remain unchanged.

## Inspect the original synthetic and full-resolution DEMs

Before rebuilding a database, run in MATLAB:

```matlab
setupProject;
report = compareGlobalDemElevations;
```

For the three DEMs side by side with a single common elevation color scale:

```matlab
report = compareGlobalDemElevations(RevisedFile="data/Synthetic_Lunar_DEM_Revised.mat");
```

This uses the same DEM loader as the optimizer, aligns the two models on
identical geographic coordinates, and plots the two elevation fields, their
difference (full minus synthetic), and the residual after fitting a low-degree
global spatial trend. Statistics are area weighted. The trend diagnostic
does not modify either DEM and does not prove a reference-datum difference.
Use `GridStepDeg=0.0625` for a denser comparison grid or
`OutputDirectory="results/dem_comparison_synthetic_vs_full"` to save the
Excel summary and EPS figure. For a local inspection of the selected CLPS
regions, the existing comparison function accepts the full DEM directly:

```matlab
[local,figures] = compareClpsDemElevations( ...
    "data/Synthetic_Lunar_DEM.mat","data/Full_Resolution_DEM.mat");
```

### Verify and compare completed full-resolution results

After both full campaigns finish, run in MATLAB:

```matlab
setupProject;
report = verifyFullResolutionStudy;
```

The verifier reads the original and full-resolution study checkpoints,
independently scores each selected network, audits every seed and FE history,
checks Monte Carlo and EKF outputs, and compares the paired cases. It never
starts optimization or modifies study/database files. Its default production
check expects 22 cases and 1,050 independent runs per campaign. The
`results/paper_study_full_resolution/verification` directory contains
`full_resolution_verification.xlsx` (audit, comparison, paired runs, and
provenance sheets) and an EPS/PDF comparison figure for global network sizes.
Cross-scores use the same physical candidate IDs only if the grids match;
these scores are unrestricted physical-network scores, not proof of feasibility
under a changed CLPS anchor set. Prior and target/anchor changes are explicitly
flagged. Pass alternative study directories as the first two arguments and
`ExpectedDemFile` if another reference DEM was used.

To generate only the additional convergence and polar location EPS/PDF figures:

```matlab
setupProject;
plots = plotFullResolutionStudy;
```

The verification command also generates these figures by default. Each
optimized domain/network size gets a convergence figure (median and
interquartile band across independent runs, using cumulative function
evaluations; early-stopped runs retain their final incumbent). Each domain
and size gets north/south polar maps with both DEM studies' final run
locations and best networks over a common full-resolution terrain backdrop.
The fixed CLPS case has locations only. Outputs go to the verification
directory; existing study results are read only.

### CLPS-only comparison with the global LOLA DEM

With `data/Full_Resolution_DEM.mat` present, keep the local revision and
the existing independently built full-resolution study untouched:

```powershell
./scripts/batch/run_clps_revised_dem.ps1 -FullTerrain -PreflightOnly
./scripts/batch/run_clps_revised_dem.ps1 -FullTerrain -UseParallel -MaxWorkers 7
./scripts/batch/run_clps_revised_dem.ps1 -FullTerrain -FinalizeOnly
```

This recomputes elevations, terrain horizons and visibility for every retained
candidate of the original frozen master (including the global random benchmark),
without recalibrating the prior or changing the candidate grid. Only the three
100-km CLPS optimizers run. The new database is in
`results/paper_domains_parallel_v1/clps_lola`; results are in
`results/paper_study_clps_lola`. Resume with the same command and unchanged inputs.

```matlab
setupProject;
report = postprocessClpsTerrainManuscript( ...
    RevisedStudyDirectory="results/paper_study_clps_lola",ClearGenerated=true);
```

The same site-labelled manuscript assets are written to the new study's
`clps_manuscript` subdirectory, without overwriting the local revision comparison.
