function writeManuscriptOperationalPerformance(ctx,results)
arguments
    ctx struct
    results table = table()
end
if isempty(results), results=evaluateManuscriptOperationalNetworks(ctx); end
% Compact aggregate table; per-spacecraft values are in the heatmaps and CSV.
fid=fopen(fullfile(ctx.out,"operational_spacecraft_performance.tex"),"w");
if fid<0, error("manuscript:Table","Cannot write operational table."); end
cleanup=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{llrrrr}","\toprule","Domain ($N_s$) & Solver & Pos. RMSE (m) & Vel. RMSE (mm/s) & Coverage (\%) & Max gap (min) \\","\midrule");
for k=1:height(ctx.best)
    c=ctx.best(k,:); r=results(results.Case==c.name,:);
    domain=c.domain; if domain=="clps_fixed", domain="Fixed CLPS"; elseif domain=="clps", domain="100-km CLPS"; else, domain="Global"; end
    solver=c.optimizer; if solver=="SEQUENTIAL", solver="Sequential"; elseif solver=="ABC", solver="ABCO"; end
    fprintf(fid,"%s\n",sprintf("%s (%d) & %s & %.2f & %.3f & %.2f & %.1f",domain,c.networkSize,solver, ...
        mean(r.PositionRmseM),mean(r.VelocityRmseMmS),mean(r.ObservableEpochPercent),max(r.MaxGapMinutes))+" \\");
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}","\par\smallskip{\footnotesize Means over four representative spacecraft; maximum gap is the worst spacecraft.}");
end
