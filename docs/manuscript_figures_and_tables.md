# Manuscript figures and tables

Run from the repository root:

    .\scripts\batch\run_manuscript_figures_and_tables.ps1

All figures are regenerated from models or completed results; no optimization/database rebuild/EKF campaign is rerun. All 17 EPS figures (also PDF) and 11 LaTeX tables are exported at the top level of results/overleaf_upload/. All_Manuscript_Tables.tex contains complete table environments for copy/paste. The results/ child folder mirrors the filenames referenced by the existing revised manuscript. Static tables retain their original definitions and citations.

The explicit MATLAB runner is scripts/manuscript/runManuscriptFiguresAndTables.m. Every plotted asset and table has an individual public function in scripts/manuscript/. Edit the relevant function and rerun only it, for example:

    setupProject
    ctx = loadManuscriptInputs();
    plotManuscriptClpsElevations(ctx)
    plotManuscriptContinuousConvergence(ctx)
    writeManuscriptContinuousPerformance(ctx)

The reference-frame and measurement schematics accept the output path directly (for example plotManuscriptRightAscension(ctx.out)). The context validates completed source data. Current manuscript tables that are hard-coded definitions are exported separately. Search figures use saved search CSVs; the RSO trajectory figure performs only the one-period physical propagation needed for the schematic. The broad discrete DEM table uses native priors and explicitly labels that limitation; the continuous comparison is controlled under the common LOLA prior.
