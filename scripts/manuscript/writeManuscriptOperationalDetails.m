function writeManuscriptOperationalDetails(ctx,results)
arguments
    ctx struct
    results table = table()
end
if isempty(results), results=evaluateManuscriptOperationalNetworks(ctx); end
fid=fopen(fullfile(ctx.out,"operational_spacecraft_details.tex"),"w"); if fid<0, error("journal:Table","Cannot write table."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{llrrrrr}","\toprule","Network & Spacecraft & \shortstack{Pos. RMSE\\(m)} & \shortstack{Vel. RMSE\\(mm/s)} & \shortstack{Pos. $3\sigma$\\(m)} & Obs. (\%) & Gap (min) \\","\midrule");
for k=1:height(results)
    r=results(k,:); d=r.Domain; if d=="clps_fixed", d="Fixed"; elseif d=="clps", d="CLPS"; else, d="Global"; end
    fprintf(fid,"%s\n",sprintf("%s %d & %s & %.2f & %.3f & %.2f & %.1f & %.0f",d,r.NetworkSize,r.Spacecraft, ...
        r.PositionRmseM,r.VelocityRmseMmS,r.PositionThreeSigmaM,r.ObservableEpochPercent,r.MaxGapMinutes)+" \\");
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}");
end
