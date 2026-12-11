function ctx=runManuscriptFiguresAndTables(outputDirectory)
% Every manuscript asset is reproducible through the individual calls below.
% Edit or comment out any call, or use loadManuscriptInputs and call one function.
arguments
    outputDirectory (1,1) string = "results/overleaf_upload"
end
previousVisibility=get(groot,"DefaultFigureVisible");
cleanup=onCleanup(@()set(groot,"DefaultFigureVisible",previousVisibility));
set(groot,"DefaultFigureVisible","off");
ctx=loadManuscriptInputs(OutputDirectory=outputDirectory);
out=ctx.out;
% FIGURES: reference frames, orbit population, global terrain, measurement geometry.
plotManuscriptMoonCenteredFrame(out);
plotManuscriptSensorCenteredFrame(out);
plotManuscriptRsoPopulation(ctx);
plotManuscriptFullLolaDem(ctx);
plotManuscriptSyntheticDem(ctx);
plotManuscriptRightAscension(out);
plotManuscriptDeclination(out);
plotManuscriptExclusion(out);
plotManuscriptGeographicDomains(ctx);
% FIGURES: numerical results.
plotManuscriptCpuGpu(ctx);
plotManuscriptFeBudget(ctx);
plotManuscriptRunCount(ctx);
plotManuscriptDomainLocations(ctx);
plotManuscriptClpsElevations(ctx);
plotManuscriptTerrainHorizons(ctx);
plotManuscriptContinuousConvergence(ctx);
plotManuscriptContinuousLocations(ctx);
% TABLES: static model definitions and results.
writeManuscriptSyntheticFeatures(out);
writeManuscriptOptimizerSettings(out);
writeManuscriptEkfSettings(out);
writeManuscriptFeEfficiency(ctx);
writeManuscriptRunEfficiency(ctx);
writeManuscriptFixedClps(ctx);
writeManuscriptDomainComparison(ctx);
writeManuscriptNetworkSizes(ctx);
writeManuscriptFilterPerformance(ctx);
writeManuscriptDemPerformance(ctx);
writeManuscriptContinuousPerformance(ctx);
packageManuscriptAssets(ctx);
fprintf("All manuscript EPS figures and LaTeX tables: %s\n",out);
end
