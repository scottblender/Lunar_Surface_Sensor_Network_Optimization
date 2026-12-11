function writeManuscriptDemCatalog(ctx)
paths=[ctx.options.SyntheticDem,ctx.options.UpscaledDem,ctx.options.FullDem];
names=["Synthetic","Revised synthetic","Full LOLA"];
definitions=["Reduced triaxial ellipsoid and localized analytic terrain features.", ...
    "Highest-resolution available synthetic representation; not independent LOLA measurements.", ...
    "Original LOLA-derived reference surface used for the primary studies."];
fid=fopen(fullfile(ctx.out,"dem_catalog.tex"),"w");
if fid<0, error("manuscript:Table","Cannot write DEM catalog."); end
cleanup=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{@{}lp{0.48\linewidth}rr@{}}","\toprule","DEM & Representation & Lat. step (deg) & Lon. step (deg) \\","\midrule");
for k=1:3
    [~,model]=digitalElevationModel.loadTriaxialLunarDem(paths(k));
    fprintf(fid,"%s\n",sprintf("%s & %s & %.5f & %.5f",names(k),definitions(k),model.latitudeSpacingDeg,model.longitudeSpacingDeg)+" \\");
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}","\par\smallskip{\footnotesize Steps are native median grid spacings before workflow pole/seam padding; they do not measure terrain accuracy.}");
end
