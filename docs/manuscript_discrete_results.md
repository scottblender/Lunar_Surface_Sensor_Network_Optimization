# Primary discrete design-domain results

Run the complete manuscript pipeline from the repository root:

    .\scripts\batch\run_manuscript_figures_and_tables.ps1

The primary full-LOLA results include discrete CLPS and global convergence, selected polar locations, Monte Carlo global reference distributions, and postprocessed design-RSO tracking. The existing 1,000 uniform global reference networks per size are reused and checked against all cases. If an entire cohort is absent, the original benchmark sampler and seed regenerate it; saved optimization results are not modified.

The operational spacecraft validation evaluates the best selected network per domain and size (fixed CLPS 3, constrained CLPS 3, global 3/5/7/10/25/100) on the four representative orbital models in rsoGeneration.operationalRsos. It reuses the full-LOLA prior, time grid and ephemerides, and common physical-candidate/object noise streams. It is a representative-orbit simulation, not a flight-ephemeris validation. The Chandrayaan-1 case is a historical orbit model. Per-network validation and provenance are cached in results/operational_spacecraft_full_lola/ and resumed automatically. The individual plot/table functions can be rerun without recomputing successful cases.

The three-model terrain supplement uses Synthetic_Lunar_DEM.mat, Synthetic_Lunar_DEM_Revised.mat, and Full_Resolution_DEM.mat. It produces native spacing metadata, global maps, CLPS transects, local horizon profiles and common-coordinate information scores with the full-LOLA prior. Revised synthetic is evaluated at identical existing network coordinates, not independently reoptimized. The original synthetic versus LOLA native-prior comparison and the common-prior continuous PSO comparison remain separate.

All EPS, PDFs, individual table fragments and source CSVs are exported in results/overleaf_upload/.
