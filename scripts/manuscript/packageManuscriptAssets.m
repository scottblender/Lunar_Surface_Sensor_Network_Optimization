function packageManuscriptAssets(ctx)
% Single flat directory for copying EPS and TeX to Overleaf.
% Also mirror the files the current manuscript references under results/.
out=ctx.out;
names=["reference_frame_moon_centered","reference_frame_sensor_centered","design_rso_family_mcrf_3d", ...
    "LOLA_Global_DEM","Synthetic_Lunar_DEM","angles_only_right_ascension_geometry", ...
    "angles_only_declination_geometry","Exclusion_Constraint_Schematic","geographic_design_domains", ...
    "cpu_gpu_comparison","fe_budget_comparison","independent_run_comparison", ...
    "full_lola_domain_locations","clps_dem_elevation_profiles","dem_profile_comparison", ...
    "continuous_discrete_convergence","continuous_discrete_locations"];
for name=names
    info=dir(fullfile(out,name+".eps"));
    if isempty(info) || info.bytes==0, error("manuscript:MissingEPS","Missing %s.eps",name); end
end
% Complete copy/paste tables, one block per caption/label; individual fragments remain editable.
fragments=["fe_budget_efficiency","independent_run_efficiency","clps_fixed_selection_table", ...
    "geographic_domain_comparison_table","global_network_sizes_table","postprocessed_performance_table", ...
    "dem_performance_comparison","continuous_discrete_performance"];
captions=["Marginal efficiency by requested FE budget.","Discrepancies from the full 1,000-run sample and marginal efficiency.", ...
    "Sequential selection of representative CLPS observers using the full LOLA DEM.", ...
    "Comparison of the three-sensor geographic design domains using the full LOLA DEM.", ...
    "Best global optimization objective by network size and solver using the full LOLA DEM.", ...
    "Post-processed coverage and filter performance of the selected full LOLA networks.", ...
    "Discrete network optimization performance using the full LOLA and synthetic DEMs.", ...
    "Global three-sensor optimization performance by terrain model and placement formulation."];
labels=["fe_budget_efficiency","independent_run_efficiency","clps_fixed_selection","geographic_domain_comparison", ...
    "global_network_sizes","postprocessed_performance","dem_performance_comparison","continuous_discrete_performance"];
allFile=fullfile(out,"All_Manuscript_Tables.tex");
fid=fopen(allFile,"w"); if fid<0, error("manuscript:Write","Cannot write table collection."); end
clean=onCleanup(@()fclose(fid));
for name=["synthetic_dem_features","optimizer_parameters","ekf_parameters"]
    fprintf(fid,"%s\n\n",fileread(fullfile(out,name+".tex")));
end
for k=1:numel(fragments)
    text=fileread(fullfile(out,fragments(k)+".tex"));
    fprintf(fid,"%s\n","\begin{table}[htbp]","\centering","\small","\caption{"+captions(k)+"}","\label{tab:"+labels(k)+"}",text,"\end{table}","");
end
clear clean
% Compatibility with current LaTeX paths, without changing the source.
sub=fullfile(out,"results"); if ~isfolder(sub), mkdir(sub); end
for name=names(13:end)
    for extension=[".eps",".pdf"]
        file=fullfile(out,name+extension);
        if ~isfile(file), error("manuscript:MissingFigure","Missing %s",file); end
        copyfile(file,sub);
    end
end
for name=fragments, copyfile(fullfile(out,name+".tex"),sub); end
% Data for inspection; no results prose is generated.
writetable(ctx.full,fullfile(out,"full_lola_study_summary.csv"));
writetable(ctx.best,fullfile(out,"full_lola_best_cases.csv"));
writetable(ctx.perf,fullfile(out,"continuous_discrete_performance.csv"));
writetable(ctx.runs,fullfile(out,"continuous_discrete_runs.csv"));
fprintf("Verified %d EPS files and %d tables.\n",numel(names),numel(fragments)+3);
end
