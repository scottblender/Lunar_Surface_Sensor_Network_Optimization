# Remaining manuscript study

The full LOLA discrete campaign is reused. Synthetic discrete three-sensor PSO is rerun with the full LOLA initial covariance if the native covariances differ; the original synthetic campaign is unchanged. The new continuous comparison uses PSO for a controlled solver comparison, rather than comparing continuous PSO with the best of multiple discrete solvers. Coordinates are continuous radians and the horizon, filtered visibility, elevation and measurement Jacobians are recomputed at each FE. The DEM is loaded once per campaign. Each seed is independently checkpointed.

From the project root:

```powershell
.\scripts\batch\run_continuous_dem_study.ps1 -PreflightOnly
.\scripts\batch\run_continuous_dem_study.ps1 -Smoke
.\scripts\batch\run_continuous_dem_study.ps1 -VerifyDiscrete
```

Preflight checks exact-grid objective parity, provenance, saved baseline files and estimates serial time. Smoke runs one seed per DEM with 120 FEs in a separate directory. Production uses 50 seeds (1000–1049), swarm 60 and 18000 FE per DEM and seed; it can be very expensive because there are 1.8 million on-the-fly evaluations. Restart the same command to resume completed seeds. Do not run multiple instances in the same output directory. A shortened budget does not produce a production comparison. A subset of runs with full budget produces a paired subset; rerun with all 50 for the manuscript.

Output: continuous_discrete_performance.csv, continuous_discrete_runs.csv, continuous_discrete_convergence.csv/pdf, continuous_discrete_locations.csv/pdf, dem_profile_comparison.csv/pdf, provenance.csv, and the discrete verification workbook if requested. The native and common-LOLA scores are separate; runtime is median per run (discrete search only, continuous includes terrain). The controlled comparison rejects differing provenance after applying the full LOLA initial covariance. The full-LOLA score uses the full-LOLA baseline prior and geometry. No discrete results or databases are modified.

## GPU implementation

GPU is the default backend. Preflight performs exact-grid and off-grid CPU/GPU parity checks and warms the kernels before timing a full swarm. Terrain, interpolated elevation, horizon and visibility are computed in double precision on the GPU; the existing scalar covariance kernel is reused. `-BatchSize 30` bounds GPU working memory without changing the swarm or FE budget. `-Backend cpu` is available for validation only; use a separate output directory. Checkpoints record backend and batch size and incompatible checkpoints are rejected. The full LOLA initial covariance is now used for all four three-sensor PSO cases. The native-prior sensitivity at previously selected sites is exported to native_to_common_prior_scores.csv. The optional existing discrete campaign verification is deliberately labeled native; its other network sizes/solvers are not controlled-prior reruns. The controlled outputs are in results/continuous_dem_common_prior/ and the separate smoke outputs in results/continuous_dem_common_prior_smoke/.
