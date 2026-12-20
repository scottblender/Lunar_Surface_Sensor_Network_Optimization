# AAS conference figure and table runner

From the MATLAB repository root, run

```matlab
setupProject
report = runConferenceFiguresAndTables;
```

The default output is `results/conference_review`. It contains 19 EPS files for 17 figures (2 and 3 have panels a and b), matching previews under `review_png`, seven complete LaTeX table floats (`Table01.tex` through `Table07.tex`), and `conference_table_latex.txt`. The same table source prints to the Command Window. Copy a complete float or use one input per table, not both. The source needs graphicx, booktabs, tabularx and the AAS bibliography. The manuscript and local study files are not tracked here.

To skip the graphics, full LOLA file, operational EKF and Monte Carlo data, run

```matlab
report = runConferenceFiguresAndTables(TablesOnly=true);
```

### Data sources

This is the original GA campaign. The main workflow reads the 20 runs at each of 3, 5, 7 and 10 sensors for **both** information and coverage. The campaign readers enforce 12,000 evaluations on September 18–19, 2026 (southern hemisphere), and 6,000 on September 15 (restricted south-polar band). The restricted sensor coordinates are evaluated in the common physical model. No optimization or new random-network sampling is performed. Post-selection EKF and visibility checks are recomputed.

Expected local inputs include

- The 16 original `study_summary.mat` files in their timestamped study folders anywhere below `results`, including moved archives. Each summary already includes the 20 run states. Separate per-run files are unnecessary. The September 15 production window runs from 11:52:08 through 15:48:19. The three-sensor coverage case at 12:19:33 may be under `results/archive/optimization_runs_archive_20260915` while the others are in `results/archive/optimization_runs_archive_20260918`. Leave both folders intact.
- The original southern `optimization_database.mat` is optional. The runner checks the results root, `results/archive/optimization_database.mat` and siblings of the run folders. If unavailable, incompatible or larger than 4 GiB in memory, it builds only the winning sites in memory from the original synthetic DEM and production physics, including the fixed 500-sample IOD calibration. All eight southern winners must reproduce their archived cost, information and coverage to within 1e-6. It never writes a replacement database. An explicit `DatabaseFile` must be valid.
- A completed v7 uniform-database study saved as `monte_carlo_results.mat` anywhere under `results`, with 1,000 draws per objective and size. The source dates and nominal costs are checked.
- `data/Synthetic_Lunar_DEM.mat` for the study and `data/Full_Resolution_DEM.mat` for the reference maps.

To check for the two sets of eight summaries without building anything, run `[south,polar] = findConferenceStudies("results");`. If a study is absent, point the directory options at the original archive. The journal campaign has different domains, targets or priors and cannot supply missing GA summaries. The selected sources are recorded in `report.southernStudies`, `report.polarStudies` and `report.databaseSource`.

If inputs are elsewhere, override only the paths needed. Omit DatabaseFile for automatic recovery.

```matlab
report = runConferenceFiguresAndTables("results/aas_review", ...
    ResultsDirectory="D:/work/results", ...
    RestrictedResultsDirectory="D:/work/results", ...
    MonteCarloFile="D:/work/results/monte_carlo_robustness/case/monte_carlo_results.mat", ...
    SyntheticDem="D:/work/data/Synthetic_Lunar_DEM.mat", ...
    FullDem="D:/work/data/Full_Resolution_DEM.mat");
```

### Comparing the two domains

The eight September 15 polar winners retain their original coordinates and objective labels. The runner verifies their IDs on the original 3,110-site grid and checks saved costs against the corresponding scores. It then evaluates those fixed networks on the same physical model as the southern winners. Sites on the polar boundary are evaluated at their exact locations even when absent from the southern grid. This does not establish that the transferred networks would win a new optimization.

`polar_score_comparison.csv` and `report.polarScores` show the archived and common-model scores, with differences computed as common minus archived. Review any flagged rows before quoting results. A difference alone cannot establish its cause. The archived studies remain unchanged.

### Figure order

| EPS stem | Content |
| --- | --- |
| AAS01 | Southern design domain, polar band and named CLPS regions |
| AAS02a, AAS02b | Moon-centered and local frames |
| AAS03a, AAS03b | Right ascension and declination |
| AAS04 | Design RSO family in the rotating frame |
| AAS05, AAS06 | LOLA and synthetic elevations on common scales |
| AAS07, AAS08 | Exclusion geometry and optimization workflow |
| AAS09 | Mean best-so-far costs and one sample standard deviation |
| AAS10 | Gains in the independently optimized scores per additional sensor |
| AAS11 | Selection frequency and best locations by objective and network size |
| AAS12, AAS17 | Design and operational tracking, in metres and percent |
| AAS13 | Screening for information-driven ten-sensor networks |
| AAS14 | Random-network benchmark at all four network sizes |
| AAS15 | Ten-sensor locations with separate latitude ranges |
| AAS16 | Scores of the GA-selected networks on the common model |

Use the AAS-prefixed files at their full bounding boxes without legacy trim settings. The runner borrows the journal style and geometric plotting functions, but reads no journal optimizer results. The GA summary reports minimized costs. Table 7 evaluates both scores on the information winner, whereas AAS16 plots the common-model score for each objective's original winner. Only use outputs from a completed call. Rerunning replaces same-named files and leaves unrelated files alone.

Run `setupProject; assertSuccess(runtests('tests/conference'))` for the synthetic export and database recovery tests without local campaign files. The full reconstruction test calibrates the prior twice and may take several minutes. The standard smoke suite runs the quick archive, coordinate, table and export checks.
