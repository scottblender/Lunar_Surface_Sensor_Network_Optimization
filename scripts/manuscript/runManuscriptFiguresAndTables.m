function ctx=runManuscriptFiguresAndTables(outputDirectory,subset)
% Every manuscript asset is reproducible through the individual calls below.
% Edit or comment out any call, or use loadManuscriptInputs and call one function.
arguments
    outputDirectory (1,1) string = "results/overleaf_review"
    subset (1,1) string {mustBeMember(subset,["all","tracking"])} = "all"
end
previousVisibility=get(groot,"DefaultFigureVisible");
cleanup=onCleanup(@()set(groot,"DefaultFigureVisible",previousVisibility));
set(groot,"DefaultFigureVisible","off");
ctx=loadManuscriptInputs(OutputDirectory=outputDirectory);
out=ctx.out;
if subset=="tracking"
    plotManuscriptRsoPopulation(ctx);
    plotManuscriptDesignTracking(ctx);
    plotManuscriptOperationalOrbits(ctx);
    operational=evaluateManuscriptOperationalNetworks(ctx);
    plotManuscriptOperationalTracking(ctx,operational);
    return
end
% FIGURES: reference frames, orbit population, global terrain, measurement geometry.
plotManuscriptMoonCenteredFrame(out);
plotManuscriptSensorCenteredFrame(out);
plotManuscriptRsoPopulation(ctx);
plotManuscriptFullLolaDem(ctx);
plotManuscriptSyntheticDem(ctx);
plotManuscriptRevisedSyntheticDem(ctx);
plotManuscriptRightAscension(out);
plotManuscriptDeclination(out);
plotManuscriptExclusion(out);
plotManuscriptGeographicDomains(ctx);
% FIGURES: numerical results.
plotManuscriptCpuGpu(ctx);
plotManuscriptFeBudget(ctx);
plotManuscriptRunCount(ctx);
plotManuscriptDomainLocations(ctx);
plotManuscriptClpsConvergence(ctx);
plotManuscriptGlobalConvergence(ctx);
plotManuscriptGlobalPolarLocations(ctx);
plotManuscriptMonteCarlo(ctx);
plotManuscriptMonteCarloBySize(ctx);
plotManuscriptGlobalNetworkBoxplots(ctx);
plotManuscriptDiminishingReturns(ctx);
plotManuscriptClpsPolarLocations(ctx);
for solver=["GA","PSO","ABC"]
    for hemisphere=["south","north"]
        plotManuscriptGlobalPolarBySolver(ctx,solver,hemisphere);
    end
end
plotManuscriptDesignTracking(ctx);
plotManuscriptRsoGeometryPerformance(ctx);
operational=evaluateManuscriptOperationalNetworks(ctx);
plotManuscriptOperationalTracking(ctx,operational);
operationalOrbits=plotManuscriptOperationalOrbits(ctx);
% Supplemental terrain sensitivity and continuous formulation.
plotManuscriptThreeDemGeography(ctx);
plotManuscriptClpsElevations(ctx);
plotManuscriptTerrainHorizons(ctx);
plotManuscriptContinuousConvergence(ctx);
plotManuscriptContinuousLocations(ctx);
% Print paste-ready LaTeX and retain a text copy outside the manuscript inputs.
printManuscriptTables(ctx,operational,operationalOrbits.catalog);
packageManuscriptAssets(ctx);
end
