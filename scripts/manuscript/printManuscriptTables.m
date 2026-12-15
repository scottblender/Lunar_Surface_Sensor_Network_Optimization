function outputFile=printManuscriptTables(ctx,operational,catalog)
% Print the tabular blocks used in sn-article.tex and save a plain-text copy.
% The existing data writers use disposable files. The manuscript needs no
% generated table files and retains its captions, labels, and table layout.
scratch=string(tempname);
[ok,message]=mkdir(scratch);
if ~ok
    error("manuscript:TableScratch","Unable to create a temporary directory: %s",message);
end
cleanup=onCleanup(@()rmdir(scratch,"s"));
staged=ctx;
staged.out=scratch;

writeManuscriptOptimizerSettings(scratch);
writeManuscriptEkfSettings(scratch);
writeManuscriptFixedClps(staged);
writeManuscriptDomainComparison(staged);
writeManuscriptNetworkSizes(staged);
writeManuscriptFilterPerformance(staged);
writeManuscriptAllTrackingResults(staged);
writeManuscriptOperationalPerformance(staged,operational);
writeManuscriptOperationalDetails(staged,operational);
writeManuscriptThreeDemScores(staged);
writeManuscriptContinuousPerformance(staged);
writeManuscriptAllSolverResults(staged);
writeManuscriptSyntheticFeatures(scratch);
writeManuscriptDemPerformance(staged);
writeManuscriptFeEfficiency(staged);
writeManuscriptRunEfficiency(staged);

% The order follows the manuscript, including the spacecraft initialization table.
names=["optimizer_parameters","ekf_parameters","clps_fixed_selection_table", ...
    "geographic_domain_comparison_table","global_network_sizes_table", ...
    "postprocessed_performance_table","all_discrete_tracking_results", ...
    "operational_orbit_initial_conditions","operational_spacecraft_performance", ...
    "operational_spacecraft_details","three_dem_common_site_scores", ...
    "continuous_discrete_performance","all_discrete_solver_results", ...
    "synthetic_dem_features","dem_performance_comparison", ...
    "fe_budget_efficiency","independent_run_efficiency"];
blocks=strings(size(names));
for k=1:numel(names)
    name=names(k);
    if name=="operational_orbit_initial_conditions"
        rows=operationalOrbitRows(catalog);
    else
        text=fileread(fullfile(scratch,name+".tex"));
        match=regexp(text, ...
            '(?ms)^[ \t]*\\begin\{tabular\}[^\r\n]*\r?\n(.*?)^[ \t]*\\end\{tabular\}', ...
            'tokens','once');
        if isempty(match)
            error("manuscript:TableBlock","Expected a tabular body in %s.",name);
        end
        rows=strip(string(match{1}),"right");
    end
    blocks(k)="% BEGIN TABLE ROWS: "+name+newline+rows+newline+ ...
        "% END TABLE ROWS: "+name;
end
% Use a string scalar so concatenation preserves both line breaks.
lineBreak=string(newline);
latex=strjoin(blocks,lineBreak+lineBreak)+lineBreak;
outputFile=fullfile(ctx.out,"manuscript_table_latex.txt");
fid=fopen(outputFile,"wt","n","UTF-8");
if fid<0
    error("manuscript:TablePrintout","Unable to open %s.",outputFile);
end
closeFile=onCleanup(@()fclose(fid));
fprintf(fid,"%s",latex);
fprintf(1,"%s",latex);
fprintf(1,"\nLaTeX table printout: %s\n",outputFile);
end

function rows=operationalOrbitRows(catalog)
values=[catalog.PeriapsisAltitudeKm,catalog.ApoapsisAltitudeKm, ...
    rad2deg(catalog.InclinationRad),rad2deg(catalog.RaanRad), ...
    rad2deg(catalog.ArgumentOfPeriapsisRad),rad2deg(catalog.TrueAnomalyRad)];
header=[
    "\toprule"
    "Spacecraft & $h_{\mathrm{p}}$ (km) & $h_{\mathrm{a}}$ (km) & $i$ (deg) & $\Omega$ (deg) & $\omega$ (deg) & $\nu_0$ (deg) \\"
    "\midrule"
];
data=strings(height(catalog),1);
for k=1:height(catalog)
    data(k)=sprintf("%s & %.1f & %.1f & %.3f & %.0f & %.0f & %.0f", ...
        catalog.Name(k),values(k,:))+" \\";
end
rows=strjoin([header;data;"\bottomrule"],newline);
end
