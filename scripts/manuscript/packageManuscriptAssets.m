function packageManuscriptAssets(ctx)
% Validate the flat manuscript deliverables and archive redundant exports.
out=ctx.out;
[names,descriptive]=manuscriptFigureNames();
names=reshape(names,1,[]);
for name=names
    info=dir(fullfile(out,name+".eps"));
    if isempty(info) || info.bytes==0, error("manuscript:MissingEPS","Missing %s.eps",name); end
end
% The paper includes table bodies inline; MATLAB writes the copyable blocks as text.
required="manuscript_table_latex.txt";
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
        if ismember(lower(ext),[".pdf",".csv",".xlsx",".png"]) || ...
                ismember(name,descriptive+".eps") || ...
                ismember(name,manuscriptLegacyTableFiles())
            extras(end+1)=name;
        end
    end
end
for name=reshape(descriptive,1,[])
    preview=fullfile("review_png",name+".png");
    if isfile(fullfile(out,preview)), extras(end+1)=preview; end
end
if ~isempty(extras)
    if ~isfolder(archiveRoot), mkdir(archiveRoot); end
    archiveDir=fullfile(archiveRoot,outputName+"_auxiliary_"+string(datetime("now",Format="yyyyMMdd_HHmmss_SSS")));
    if isfolder(archiveDir), archiveDir=string(tempname(archiveRoot)); end
    mkdir(archiveDir);
    for name=extras
        target=fullfile(archiveDir,name);
        if ~isfolder(fileparts(target)), mkdir(fileparts(target)); end
        [ok,msg]=movefile(fullfile(out,name),target);
        if ~ok, error("manuscript:Archive","Could not archive %s: %s",name,msg); end
    end
    fprintf("Archived non-submission exports: %s\n",archiveDir);
end
fprintf("Generated %d EPS figures, %d review PNGs, and manuscript_table_latex.txt.\n",numel(names),numel(names));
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
