# Journal manuscript asset review

The runner stages outputs in results/overleaf_review/ rather than overwriting results/overleaf_upload/. Run:

    .\scripts\batch\run_manuscript_figures_and_tables.ps1

Review PDF/EPS figures and review_png/ at publication scale before copying to Overleaf. figure_review_manifest.csv lists all expected figures and explicitly marks visual review pending. The runner checks output existence, not subjective legibility.

The results are grouped into main figures (three design domains, random reference, global optimizer distributions and marginal returns, representative polar geography, and operational validation) and appendix figures (all convergence, solver-specific hemisphere maps, full Monte Carlo cohorts, detailed tracking and terrain/continuous comparisons). Archive data and caches are preserved. No optimization is rerun.

Figure formatting uses explicit physical aspect, Arial sizes, shared labels and legends, compact ticks, line styles, uniform elevation/frequency color scales, and EPS/PDF outputs. The existing CPU/GPU and search-setting functions are unchanged. Figures may still require a visual review after export on the submitting machine.

Monte Carlo reference data are distinct from optimized-run distributions. MC panels show the 1,000 uniform random networks in one box and optimized values as horizontal lines, with independent vertical scales by network size. Polar color is percentage of independent runs selecting at least one site in each latitude-longitude bin; red markers denote the best selected network. The primary polar summary shows representative sizes, and the appendix includes all six sizes for every solver and hemisphere.
