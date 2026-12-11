function ctx=loadManuscriptInputs(options)
% Read-only postprocessing of completed paper campaigns.
arguments
    options.OutputDirectory (1,1) string = "results/overleaf_upload"
    options.FullStudy (1,1) string = "results/paper_study_full_resolution"
    options.SyntheticStudy (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.ContinuousStudy (1,1) string = "results/continuous_dem_common_prior"
    options.SearchDirectory (1,1) string = "results/manuscript_search"
    options.FullDem (1,1) string = "data/Full_Resolution_DEM.mat"
    options.SyntheticDem (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    options.UpscaledDem (1,1) string = "data/Synthetic_Lunar_DEM_Revised.mat"
end
root=options.OutputDirectory; out=root;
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

anchors=readtable(fullfile(options.FullStudy,"active_clps_anchors.csv"),TextType="string");
best=table();
for domain=["clps_fixed","clps","global"]
    for count=unique(full.networkSize(full.domain==domain)).'
        subset=full(full.domain==domain & full.networkSize==count,:);
        [~,k]=min(subset.objective); best=[best;subset(k,:)];
    end
end
ctx=struct("options",options,"out",out,"full",full,"syn",syn,"study",s,"old",old, ...
    "perf",perf,"runs",runs,"anchors",anchors,"best",best);
end
