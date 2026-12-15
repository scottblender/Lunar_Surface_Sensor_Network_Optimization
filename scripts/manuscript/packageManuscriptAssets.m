function packageManuscriptAssets(ctx)
% Validate the flat manuscript deliverables and archive redundant exports.
out=ctx.out;
names=["reference_frame_moon_centered","reference_frame_sensor_centered","design_rso_family_mcrf_3d", ...
    "LOLA_Global_DEM","Synthetic_Lunar_DEM","angles_only_right_ascension_geometry", ...
    "angles_only_declination_geometry","Exclusion_Constraint_Schematic","geographic_design_domains", ...
    "cpu_gpu_comparison","fe_budget_comparison","independent_run_comparison", ...
    "full_lola_domain_locations","clps_dem_elevation_profiles","dem_profile_comparison", ...
    "continuous_discrete_convergence","continuous_discrete_locations", ...
    "Synthetic_Lunar_DEM_Revised","clps_discrete_convergence","global_discrete_convergence","global_discrete_polar_locations", ...
    "global_monte_carlo_comparison","rso_geometry_performance","design_rso_tracking_performance","operational_spacecraft_tracking","operational_spacecraft_orbits","three_dem_geographic_comparison", ...
    "global_monte_carlo_by_size","global_network_boxplots","global_diminishing_returns","clps_polar_frequency", ...
    "global_polar_ga_south","global_polar_ga_north","global_polar_pso_south","global_polar_pso_north","global_polar_abc_south","global_polar_abc_north"];
for name=names
    info=dir(fullfile(out,name+".eps"));
    if isempty(info) || info.bytes==0, error("manuscript:MissingEPS","Missing %s.eps",name); end
end
% The paper includes table bodies inline; MATLAB writes the copyable blocks as text.
required=["manuscript_table_latex.txt","operational_spacecraft_orbits.pdf"];
for name=required
    info=dir(fullfile(out,name));
    if isempty(info) || info.bytes==0
        error("manuscript:MissingOutput","Missing or empty %s.",name);
    end
end
for name=names
    info=dir(fullfile(out,"review_png",name+".png"));
    if isempty(info) || info.bytes==0, error("manuscript:MissingPreview","Missing %s.png",name); end
end

% Older runners produced duplicate PDFs, an aggregate TeX file and a nested
% results directory. CSV/XLSX diagnostics are useful locally but not in Overleaf.
% Preserve these in a timestamped archive outside the submission folder.
[~,outputName]=fileparts(out);
parent=fileparts(out); if strlength(parent)==0, parent="."; end
archiveRoot=fullfile(parent,"archive");
items=dir(out); extras=string.empty(1,0);
for k=1:numel(items)
    name=string(items(k).name);
    if items(k).isdir
        if name=="results", extras(end+1)=name; end
    else
        [~,~,ext]=fileparts(name);
        if name~="operational_spacecraft_orbits.pdf" && ...
                (ismember(lower(ext),[".pdf",".csv",".xlsx",".png"]) || ...
                 ismember(name,manuscriptLegacyTableFiles()))
            extras(end+1)=name;
        end
    end
end
if ~isempty(extras)
    if ~isfolder(archiveRoot), mkdir(archiveRoot); end
    archiveDir=fullfile(archiveRoot,outputName+"_auxiliary_"+string(datetime("now",Format="yyyyMMdd_HHmmss_SSS")));
    if isfolder(archiveDir), archiveDir=string(tempname(archiveRoot)); end
    mkdir(archiveDir);
    for name=extras
        [ok,msg]=movefile(fullfile(out,name),fullfile(archiveDir,name));
        if ~ok, error("manuscript:Archive","Could not archive %s: %s",name,msg); end
    end
    fprintf("Archived non-submission exports: %s\n",archiveDir);
end
fprintf("Generated %d EPS figures, the operational orbit PDF, %d review PNGs, and manuscript_table_latex.txt.\n",numel(names),numel(names));
end

function names=manuscriptLegacyTableFiles()
% Archive only table fragments written by earlier releases.
names=["synthetic_dem_features","optimizer_parameters","ekf_parameters", ...
    "fe_budget_efficiency","independent_run_efficiency","clps_fixed_selection_table", ...
    "geographic_domain_comparison_table","global_network_sizes_table", ...
    "postprocessed_performance_table","operational_spacecraft_performance", ...
    "operational_spacecraft_details","all_discrete_solver_results", ...
    "all_discrete_tracking_results","dem_catalog","three_dem_common_site_scores", ...
    "dem_performance_comparison","continuous_discrete_performance", ...
    "All_Manuscript_Tables"]+".tex";
end
