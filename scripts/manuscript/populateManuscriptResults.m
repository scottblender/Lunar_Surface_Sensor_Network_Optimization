function report=populateManuscriptResults(options)
% Read-only postprocessing of completed paper campaigns.
arguments
    options.OutputDirectory (1,1) string = "results/manuscript_assets"
    options.FullStudy (1,1) string = "results/paper_study_full_resolution"
    options.SyntheticStudy (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.ContinuousStudy (1,1) string = "results/continuous_dem_common_prior"
    options.SearchDirectory (1,1) string = "results/manuscript_search"
    options.FullDem (1,1) string = "data/Full_Resolution_DEM.mat"
    options.SyntheticDem (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    options.UpscaledDem (1,1) string = "data/Synthetic_Lunar_DEM_Revised.mat"
end
root=options.OutputDirectory; out=fullfile(root,"results");
if ~isfolder(out), mkdir(out); end
full=readtable(fullfile(options.FullStudy,"study_summary.csv"),TextType="string");
syn=readtable(fullfile(options.SyntheticStudy,"study_summary.csv"),TextType="string");
a=load(fullfile(options.FullStudy,"study.mat"),"study"); s=a.study;
a=load(fullfile(options.SyntheticStudy,"study.mat"),"study"); old=a.study;
if s.status~="complete" || old.status~="complete" || ~isequal(s.casePlan,old.casePlan) || ~isequal(full.name,syn.name)
    error("manuscript:Plan","Discrete campaigns must be complete with matching plans.");
end
cs=options.ContinuousStudy;
p=readtable(fullfile(cs,"provenance.csv"),TextType="string");
if ~all(p.Identical) || ~all(ismember(["Prior","Targets","Grid","Model"],p.Check))
    error("manuscript:Provenance","Use the completed common-prior comparison.");
end
perf=readtable(fullfile(cs,"continuous_discrete_performance.csv"),TextType="string");
runs=readtable(fullfile(cs,"continuous_discrete_runs.csv"),TextType="string");
for d=["LOLA","Synthetic"]
    for f=["Discrete","Continuous"]
        row=perf(perf.DEM==d & perf.Formulation==f,:);
        r=runs(runs.DEM==d & runs.Formulation==f,:);
        if height(row)~=1 || height(r)~=s.config.numberOfRuns || row.Runs~=height(r) || ...
                ~isequal(sort(r.Seed),(s.config.baseSeed+(0:s.config.numberOfRuns-1)).') || ...
                any(r.FE~=s.config.functionEvaluationBudget) || ...
                abs(min(r.Objective)-row.BestJ)>1e-8 || abs(median(r.Objective)-row.MedianJ)>1e-8
            error("manuscript:Continuous","Incomplete or inconsistent %s %s results.",d,f);
        end
    end
end
for name=["cpu_gpu_comparison.eps","fe_budget_comparison.eps","independent_run_comparison.eps"]
    copyfile(fullfile(options.SearchDirectory,name),fullfile(root,name));
end
for name=["cpu_gpu_timing.csv","cpu_gpu_agreement.csv","fe_budget_summary.csv","independent_run_summary.csv"]
    copyfile(fullfile(options.SearchDirectory,name),fullfile(out,name));
end
plotGeographicDesignDomains(string(s.config.masterDatabaseFile),options.FullDem,root);
for name=["dem_profile_comparison.pdf","continuous_discrete_convergence.pdf","continuous_discrete_locations.pdf", ...
        "dem_profile_comparison.csv","continuous_discrete_convergence.csv","continuous_discrete_locations.csv", ...
        "continuous_discrete_runs.csv","continuous_discrete_performance.csv","native_to_common_prior_scores.csv","provenance.csv", ...
        "continuous_gpu_benchmark.csv"]
    copyfile(fullfile(cs,name),fullfile(out,name));
end
writetable(full,fullfile(out,"full_lola_study_summary.csv"));
n=height(full); ratio=nan(n,1);
for k=1:n
    if full.optimizer(k)=="SEQUENTIAL", continue; end
    a=sortrows(readtable(fullfile(options.FullStudy,full.name(k),"independent_runs.csv")),"seed");
    b=sortrows(readtable(fullfile(options.SyntheticStudy,syn.name(k),"independent_runs.csv")),"seed");
    if ~isequal(a.seed,b.seed) || height(a)~=s.config.numberOfRuns || ...
            any(a.requestedFE~=s.config.functionEvaluationBudget) || any(b.requestedFE~=s.config.functionEvaluationBudget)
        error("manuscript:DiscreteRuns","Run pairing or budget mismatch: %s",full.name(k));
    end
    ratio(k)=median(a.runtimeSeconds)/median(b.runtimeSeconds);
end
native=table(full.name,full.domain,full.networkSize,full.optimizer,full.objective,syn.objective, ...
    full.objective-syn.objective,ratio,'VariableNames',{'Case','Domain','NetworkSize','Solver','LolaBest','SyntheticBest','DeltaJ','TimeRatio'});
writetable(native,fullfile(out,"dem_performance_comparison.csv"));
verification=fullfile(cs,"native_discrete_verification","full_resolution_verification.xlsx");
if isfile(verification), copyfile(verification,fullfile(out,"native_discrete_verification.xlsx")); end
rows=strings(n,6);
for k=1:n
    rows(k,:)=[domainLabel(native.Domain(k),native.NetworkSize(k)),solverLabel(native.Solver(k)), ...
        fmt(native.LolaBest(k),"%.5f"),fmt(native.SyntheticBest(k),"%.5f"),fmt(native.DeltaJ(k),"%+.5f"),fmt(ratio(k),"%.2f")];
end
writeTabular(fullfile(out,"dem_performance_comparison.tex"),"llrrrr", ...
    ["Domain ($N_s$)","Solver","$J_{\rm LOLA}$","$J_{\rm syn}$","$\Delta J$","Time ratio"],rows, ...
    "Native IOD priors; $\Delta J=J_{\rm LOLA}-J_{\rm syn}$. Time ratio is LOLA/synthetic median solver time. Differences are not terrain-only.");
rows=strings(4,5); i=0;
for d=["LOLA","Synthetic"]
    for f=["Discrete","Continuous"]
        i=i+1; r=perf(perf.DEM==d & perf.Formulation==f,:);
        name=d; if d=="LOLA", name="Full LOLA"; end
        rows(i,:)=[name,f,fmt(r.BestJ,"%.5f"),fmt(r.LolaEvaluatedJ,"%.5f"),fmt(r.MedianRuntimeS,"%.2f")];
    end
end
writeTabular(fullfile(out,"continuous_discrete_performance.tex"),"llrrr", ...
    ["DEM","Formulation","Best $J$","LOLA-evaluated $J$","Runtime (s)"],rows, ...
    "Common full LOLA IOD prior; runtime is median solver time per run. PSO, 50 paired seeds.");
stages=readtable(fullfile(options.FullStudy,"sequential_stages.csv"),TextType="string");
anchors=readtable(fullfile(options.FullStudy,"active_clps_anchors.csv"),TextType="string");
[ok,idx]=ismember(stages.SiteId,anchors.SiteId);
if ~all(ok), error("manuscript:Sites","Unknown sequential site ID."); end
rows=strings(height(stages),5);
for k=1:height(stages)
    rows(k,:)=[string(stages.Stage(k)),anchors.Mission(idx(k)),fmt(anchors.LatitudeDeg(idx(k)),"%.3f"), ...
        fmt(wrap(anchors.LongitudeDeg(idx(k))),"%.3f"),fmt(stages.Objective(k),"%.5f")];
end
writeTabular(fullfile(out,"clps_fixed_selection_table.tex"),"rlrrr", ...
    ["Stage","CLPS site","Lat. (deg)","Lon. (deg)","$J$"],rows,"Full LOLA DEM. East-positive longitudes.");
best=table();
for domain=["clps_fixed","clps","global"]
    for count=unique(full.networkSize(full.domain==domain)).'
        subset=full(full.domain==domain & full.networkSize==count,:);
        [~,k]=min(subset.objective); best=[best;subset(k,:)];
    end
end
writetable(best,fullfile(out,"full_lola_best_cases.csv"));
three=full(full.networkSize==3,:);
rows=strings(height(three),4);
for k=1:height(three)
    rows(k,:)=[domainLabel(three.domain(k),3),solverLabel(three.optimizer(k)),fmt(three.objective(k),"%.5f"), ...
        fmt(100*three.fractionRandomNoBetter(k),"%.1f")];
end
writeTabular(fullfile(out,"geographic_domain_comparison_table.tex"),"llrr", ...
    ["Domain ($N_s$)","Solver","Best $J$","Random no better (\%)"],rows,"Full LOLA DEM; random reference is global.");
sizes=unique(full.networkSize(full.domain=="global"));
rows=strings(numel(sizes),5);
for k=1:numel(sizes)
    count=sizes(k); subset=full(full.domain=="global" & full.networkSize==count,:);
    vals=nan(1,3); solvers=["GA","PSO","ABC"];
    for j=1:3
        rr=subset(subset.optimizer==solvers(j),:);
        if height(rr)~=1, error("manuscript:Global","Missing global solver case."); end
        vals(j)=rr.objective;
    end
    [~,j]=min(vals); bestCase=subset(subset.optimizer==solvers(j),:);
    rows(k,:)=[string(count),fmt(vals(1),"%.5f"),fmt(vals(2),"%.5f"),fmt(vals(3),"%.5f"),fmt(100*bestCase.fractionRandomNoBetter,"%.1f")];
end
writeTabular(fullfile(out,"global_network_sizes_table.tex"),"rrrrr", ...
    ["$N_s$","GA","PSO","ABCO","Random no better (\%)"],rows,"Best objective by solver; random comparison uses the solver with the lowest objective.");
rows=strings(height(best),7);
for k=1:height(best)
    rows(k,:)=[domainLabel(best.domain(k),best.networkSize(k)),solverLabel(best.optimizer(k)), ...
        fmt(best.coverageScore(k),"%.2f"),fmt(1000*best.meanRmsPositionErrorKm(k),"%.2f"), ...
        fmt(1e6*best.meanRmsVelocityErrorKmS(k),"%.3f"),fmt(1000*best.meanPositionThreeSigmaKm(k),"%.2f"), ...
        fmt(1e6*best.meanVelocityThreeSigmaKmS(k),"%.3f")];
end
writeTabular(fullfile(out,"postprocessed_performance_table.tex"),"llrrrrr", ...
    ["Domain ($N_s$)","Solver","Coverage","\shortstack{Pos. RMSE\\(m)}","\shortstack{Vel. RMSE\\(mm/s)}","\shortstack{Pos. $3\sigma$\\(m)}","\shortstack{Vel. $3\sigma$\\(mm/s)}"], ...
    rows,"Full LOLA DEM; minimum-objective network in each domain and size. Coverage is mean observable epochs per RSO.");
[dem1,~]=digitalElevationModel.loadTriaxialLunarDem(options.SyntheticDem);
[dem2,~]=digitalElevationModel.loadTriaxialLunarDem(options.UpscaledDem);
[dem3,~]=digitalElevationModel.loadTriaxialLunarDem(options.FullDem);
exportClpsTransects(anchors,{dem1,dem2,dem3},out);
exportDomainMap(best,options.FullStudy,dem3,anchors,out);
% Search-setting table fragments for reproducibility (existing manuscript values remain intact).
fe=readtable(fullfile(options.SearchDirectory,"fe_budget_summary.csv"));
run=readtable(fullfile(options.SearchDirectory,"independent_run_summary.csv"));
rows=strings(height(fe),2);
for k=1:height(fe), rows(k,:)=[string(fe.RequestedFE(k)),fmt(fe.Efficiency(k),"%.5f")]; end
writeTabular(fullfile(out,"fe_budget_efficiency.tex"),"rr",["Requested FEs","Marginal efficiency"],rows,"");
rows=strings(height(run),4);
for k=1:height(run), rows(k,:)=[string(run.IndependentRuns(k)),fmt(run.MeanObjectiveError(k),"%.7g"),fmt(run.MaxDistanceStatisticErrorKm(k),"%.5g"),fmt(run.Efficiency(k),"%.5f")]; end
writeTabular(fullfile(out,"independent_run_efficiency.tex"),"rrrr",["Runs","Mean objective error","Distance error (km)","Marginal efficiency"],rows,"");
sectionTable(out,"clps_fixed_section.tex","clps_fixed_selection_table.tex", ...
    "Sequential selection of representative CLPS observers using the full LOLA DEM.","tab:clps_fixed_selection");
sectionTable(out,"domain_comparison_section.tex","geographic_domain_comparison_table.tex", ...
    "Comparison of the three-sensor geographic design domains using the full LOLA DEM.","tab:geographic_domain_comparison");
appendFigure(out,"domain_comparison_section.tex","full_lola_domain_locations.pdf", ...
    "Selected three-sensor networks (red) and active CLPS reference sites (white) on the full LOLA DEM.","fig:full_lola_domain_locations");
sectionTable(out,"global_network_section.tex","global_network_sizes_table.tex", ...
    "Best global optimization objective by network size and solver using the full LOLA DEM.","tab:global_network_sizes");
sectionTable(out,"postprocessed_section.tex","postprocessed_performance_table.tex", ...
    "Post-processed coverage and filter performance of the selected full LOLA networks.","tab:postprocessed_performance");
book=fullfile(out,"manuscript_results.xlsx");
writetable(full,book,Sheet="FullLOLA",WriteMode="overwritesheet");
writetable(best,book,Sheet="BestCases",WriteMode="overwritesheet");
writetable(native,book,Sheet="NativeDEMComparison",WriteMode="overwritesheet");
writetable(perf,book,Sheet="CommonPriorPSO",WriteMode="overwritesheet");
writetable(runs,book,Sheet="CommonPriorRuns",WriteMode="overwritesheet");
writetable(readtable(fullfile(out,"clps_dem_elevation_profiles.csv")),book,Sheet="CLPSTransects",WriteMode="overwritesheet");
report=struct("outputDirectory",root,"fullCases",height(full),"continuousCases",height(perf),"workbook",book);
fprintf("Manuscript assets complete: %s\n",root); disp(perf);
end

function exportClpsTransects(anchors,dem,out)
distance=(-100:0.25:100).'; R=1737.4; n=height(anchors); data=table();
fig=figure("Visible","off","Color","w","Position",[100 100 1000 760]); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,ceil(n/2),2,"TileSpacing","compact","Padding","compact");
colors=[.17 .42 .70;.80 .39 .10;.12 .14 .16]; styles=["--","-.","-"]; h=gobjects(3,1);
for k=1:n
    phi=deg2rad(anchors.LatitudeDeg(k)); lam=deg2rad(anchors.LongitudeDeg(k)); delta=distance/R;
    lat=asin(sin(phi).*cos(delta)); lon=mod(lam+atan2(sin(delta).*cos(phi),cos(delta)-sin(phi).*sin(lat)),2*pi);
    z=zeros(numel(distance),3);
    for j=1:3, z(:,j)=dem{j}(lat,lon); end
    if any(~isfinite(z),"all"), error("manuscript:Transect","Nonfinite DEM value at %s.",anchors.SiteId(k)); end
    data=[data;table(repmat(anchors.SiteId(k),numel(distance),1),repmat(anchors.Mission(k),numel(distance),1), ...
        distance,rad2deg(lat),wrap(rad2deg(lon)),z(:,1),z(:,2),z(:,3), ...
        'VariableNames',{'SiteId','Mission','DistanceKm','LatitudeDeg','LongitudeDeg','OriginalSyntheticKm','UpscaledSyntheticKm','FullLolaKm'})];
    ax=nexttile(layout); hold(ax,"on");
    for j=1:3, h(j)=plot(ax,distance,z(:,j),styles(j),Color=colors(j,:),LineWidth=1.45); end
    xline(ax,0,":","HandleVisibility","off"); grid(ax,"on"); title(ax,anchors.Mission(k),"Interpreter","none","FontSize",9);
    xlabel(ax,"Signed surface distance (km)"); ylabel(ax,"Elevation (km)"); xlim(ax,[-100 100]);
end
lg=legend(h,["Original synthetic","Upscaled synthetic","Full LOLA"],"Orientation","horizontal","Box","off");
lg.Layout.Tile="south";
exportgraphics(fig,fullfile(out,"clps_dem_elevation_profiles.pdf"),ContentType="vector");
writetable(data,fullfile(out,"clps_dem_elevation_profiles.csv"));
end

function exportDomainMap(best,folder,dem,anchors,out)
fig=figure("Visible","off","Color","w","Position",[100 100 1040 390]); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,1,3,"TileSpacing","compact","Padding","compact");
[lon,lat]=meshgrid(-180:2:180,-90:2:90);
z=dem(deg2rad(lat),mod(deg2rad(lon),2*pi));
rows=best(best.networkSize==3,:);
for k=1:height(rows)
    ax=nexttile(layout); imagesc(ax,[-180 180],[-90 90],z); axis(ax,"xy"); hold(ax,"on"); colormap(ax,gray);
    c=readtable(fullfile(folder,rows.name(k),"selected_network.csv"));
    scatter(ax,wrap(anchors.LongitudeDeg),anchors.LatitudeDeg,20,"w","o","LineWidth",1);
    scatter(ax,wrap(c.LongitudeDeg),c.LatitudeDeg,45,[.9 .25 .13],"filled","MarkerEdgeColor","k");
    xlim(ax,[-180 180]); ylim(ax,[-90 90]); xlabel(ax,"Longitude (deg)"); ylabel(ax,"Latitude (deg)");
    title(ax,domainLabel(rows.domain(k),3),"Interpreter","none"); grid(ax,"on");
end
exportgraphics(fig,fullfile(out,"full_lola_domain_locations.pdf"),ContentType="vector");
end

function writeTabular(file,columns,headers,rows,note)
fid=fopen(file,"w"); if fid<0, error("manuscript:Write","Cannot write %s",file); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{"+columns+"}","\toprule",join(headers," & ")+" \\","\midrule");
for k=1:size(rows,1), fprintf(fid,"%s\n",join(rows(k,:)," & ")+" \\"); end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}");
if note~="", fprintf(fid,"%s\n","\par\smallskip{\footnotesize "+note+"}"); end
end
function sectionTable(out,file,tableFile,caption,label)
fid=fopen(fullfile(out,file),"w"); if fid<0, error("manuscript:Write","Cannot write section."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{table}[htbp]","\centering","\small","\caption{"+caption+"}","\label{"+label+"}", ...
    "\input{results/"+tableFile+"}","\end{table}");
end
function appendFigure(out,file,figureFile,caption,label)
fid=fopen(fullfile(out,file),"a"); if fid<0, error("manuscript:Write","Cannot append figure."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{figure}[htbp]","\centering","\includegraphics[width=\linewidth]{results/"+figureFile+"}", ...
    "\caption{"+caption+"}","\label{"+label+"}","\end{figure}");
end
function s=domainLabel(domain,n)
switch domain
    case "clps_fixed", s="Fixed CLPS";
    case "clps", s="100-km CLPS";
    case "global", s="Global";
    otherwise, error("manuscript:Domain","Unknown domain %s",domain);
end
s=s+" ("+string(n)+")";
end
function s=solverLabel(s)
if s=="ABC", s="ABCO"; elseif s=="SEQUENTIAL", s="Sequential"; end
end
function s=fmt(x,format)
if isfinite(x), s=string(sprintf(format,x)); else, s="\textemdash"; end
end
function x=wrap(x)
x=mod(x+180,360)-180;
end
