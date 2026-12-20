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

- `results/optimization_database.mat` and the original `results/optimization_runs/**/study_summary.mat` with companion `run_001.mat` through `run_020.mat` and any database chunks. The saved production database path must match. 
- A completed v7 uniform-database study in `results/monte_carlo_robustness/**/monte_carlo_results.mat`, with 1,000 draws per objective and size. The source dates and nominal costs are checked.
- `data/Synthetic_Lunar_DEM.mat` for the study and `data/Full_Resolution_DEM.mat` for the reference maps.

If inputs are elsewhere, use the original database location and override the paths as needed.

```matlab
report = runConferenceFiguresAndTables("results/aas_review", ...
    ResultsDirectory="D:/work/results", ...
    DatabaseFile="D:/work/results/optimization_database.mat", ...
    RestrictedResultsDirectory="D:/work/results", ...
    MonteCarloFile="D:/work/results/monte_carlo_robustness/case/monte_carlo_results.mat", ...
    SyntheticDem="D:/work/data/Synthetic_Lunar_DEM.mat", ...
    FullDem="D:/work/data/Full_Resolution_DEM.mat");
```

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
| AAS16 | Best score for each objective and domain |

Use the AAS-prefixed files at their full bounding boxes without legacy trim settings. The runner borrows the journal style and geometric plotting functions, but reads no journal optimizer results. The GA summary reports minimized costs. Table 7 evaluates both scores on the information winner, whereas AAS16 plots the best score for each separate objective. Only use outputs from a completed call. Rerunning replaces same-named files and leaves unrelated files alone.

Run `setupProject; assertSuccess(runtests('tests/conference'))` for the synthetic export test without local campaign files.
