function report=verifyFullResolutionStudy(fullDirectory,syntheticDirectory,options)
% VERIFYFULLRESOLUTIONSTUDY Read-only audit and comparison of completed paper campaigns.
% No optimizer, database build, checkpoint modification or EKF rerun.
arguments
    fullDirectory (1,1) string = "results/paper_study_full_resolution"
    syntheticDirectory (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.ExpectedDemFile (1,1) string = "data/Full_Resolution_DEM.mat"
    options.OutputDirectory (1,1) string = ""
    options.RequireProductionPlan (1,1) logical = true
    options.MakePlots (1,1) logical = true
end
if options.OutputDirectory=="", options.OutputDirectory=fullfile(fullDirectory,"verification"); end
[reference,fullMaster,fullAudit,fullRuns]=auditCampaign(fullDirectory,options.ExpectedDemFile,options.RequireProductionPlan);
[synthetic,oldMaster,oldAudit,oldRuns]=auditCampaign(syntheticDirectory,"",options.RequireProductionPlan);
require(isequal(reference.casePlan,synthetic.casePlan),"Plan","The two case plans differ.");
for field=["numberOfRuns","baseSeed","functionEvaluationBudget","populationSize","monteCarloSamples","monteCarloSeed","objectiveBackend"]
    require(isequaln(reference.config.(field),synthetic.config.(field)), ...
        "Protocol","Campaign setting differs: "+field);
end
sameGrid=isequaln(oldMaster.candidates.latitudesRad,fullMaster.candidates.latitudesRad) && ...
    isequaln(oldMaster.candidates.longitudesRad,fullMaster.candidates.longitudesRad);
samePrior=isequaln(oldMaster.prior,fullMaster.prior);
sameTargets=isequaln(oldMaster.truth.optimizationStateHistories,fullMaster.truth.optimizationStateHistories) && ...
    isequaln(oldMaster.tracking.times,fullMaster.tracking.times) && ...
    isequaln(oldMaster.tracking.referenceStateHistories,fullMaster.tracking.referenceStateHistories);
a=sortrows(synthetic.neighborhoodAnchors,"SiteId"); b=sortrows(reference.neighborhoodAnchors,"SiteId");
sameAnchors=isequaln(a(:,["SiteId","LatitudeDeg","LongitudeDeg"]),b(:,["SiteId","LatitudeDeg","LongitudeDeg"]));
provenance=table(["Candidate grid";"IOD prior";"Target states and epochs";"CLPS anchor set"], ...
    [sameGrid;samePrior;sameTargets;sameAnchors],'VariableNames',{'Check','Identical'});
comparison=table();
for k=1:numel(reference.cases)
    a=synthetic.cases{k}; b=reference.cases{k};
    aIds=a.masterCandidateIds(:); bIds=b.masterCandidateIds(:);
    shared=NaN; oldOnFull=NaN; fullOnOld=NaN;
    if sameGrid
        shared=numel(intersect(aIds,bIds));
        % Unrestricted physical-network scores; a changed CLPS anchor set
        % may mean the other terrain's selected network is not CLPS-feasible.
        oldOnFull=optimization.networkObjective(aIds,fullMaster,"information");
        fullOnOld=optimization.networkObjective(bIds,oldMaster,"information");
    end
    av=a.runObjectives(:); bv=b.runObjectives(:);
    comparison=[comparison;table(string(a.domain),a.networkSize,string(a.optimizer),a.objective,b.objective, ...
        b.objective-a.objective,median(av),median(bv),diff(prctile(av,[25 75])),diff(prctile(bv,[25 75])), ...
        a.coverageScore,b.coverageScore,1000*a.meanRmsPositionErrorKm,1000*b.meanRmsPositionErrorKm, ...
        1e6*a.meanRmsVelocityErrorKmS,1e6*b.meanRmsVelocityErrorKmS, ...
        1000*a.meanPositionThreeSigmaKm,1000*b.meanPositionThreeSigmaKm, ...
        1e6*a.meanVelocityThreeSigmaKmS,1e6*b.meanVelocityThreeSigmaKmS, ...
        a.fractionRandomNoBetter,b.fractionRandomNoBetter,shared,oldOnFull,fullOnOld, ...
        'VariableNames',{'Domain','NetworkSize','Optimizer','SyntheticBest','FullBest','DeltaObjective', ...
        'SyntheticMedian','FullMedian','SyntheticIQR','FullIQR','SyntheticCoverage','FullCoverage', ...
        'SyntheticPositionRmseM','FullPositionRmseM','SyntheticVelocityRmseMmS','FullVelocityRmseMmS', ...
        'SyntheticPosition3SigmaM','FullPosition3SigmaM','SyntheticVelocity3SigmaMmS','FullVelocity3SigmaMmS', ...
        'SyntheticRandomNoBetter','FullRandomNoBetter','SharedCandidateCount','SyntheticNetworkOnFull','FullNetworkOnSynthetic'})]; %#ok<AGROW>
end
require(isequal(oldRuns(:,["Case","Seed"]),fullRuns(:,["Case","Seed"])),"Seeds","Paired run keys differ.");
paired=oldRuns(:,["Case","Seed"]);
paired.SyntheticObjective=oldRuns.Objective; paired.FullObjective=fullRuns.Objective;
paired.DeltaObjective=paired.FullObjective-paired.SyntheticObjective;
paired.SyntheticFE=oldRuns.FE; paired.FullFE=fullRuns.FE;
paired.SyntheticRuntimeS=oldRuns.RuntimeS; paired.FullRuntimeS=fullRuns.RuntimeS;
audit=[addvars(oldAudit,repmat("Synthetic",height(oldAudit),1),'Before',1,'NewVariableNames','Terrain'); ...
    addvars(fullAudit,repmat("Full",height(fullAudit),1),'Before',1,'NewVariableNames','Terrain')];
out=options.OutputDirectory;
if ~isfolder(out), mkdir(out); end
workbook=fullfile(out,"full_resolution_verification.xlsx");
writetable(audit,workbook,"Sheet","CaseAudit","WriteMode","overwritesheet");
writetable(comparison,workbook,"Sheet","CaseComparison","WriteMode","overwritesheet");
writetable(paired,workbook,"Sheet","PairedRuns","WriteMode","overwritesheet");
writetable(provenance,workbook,"Sheet","Provenance","WriteMode","overwritesheet");
if options.MakePlots
    plotComparison(comparison,out);
    plotFullResolutionStudy(fullDirectory,syntheticDirectory,OutputDirectory=out);
end
report=struct("audit",audit,"comparison",comparison,"pairedRuns",paired,"provenance",provenance,"workbook",workbook);
disp(provenance); disp(comparison(:,1:6));
fprintf("Verified %d cases and %d independent runs per campaign.\n",height(fullAudit),height(fullRuns));
fprintf("Output: %s\n",workbook);
if ~all(provenance.Identical)
    fprintf("Interpretation: differing priors, targets, grids or anchors confound a terrain-only attribution.\n");
end
end

function [s,master,audit,runsOut]=auditCampaign(folder,expected,production)
saved=load(fullfile(folder,"study.mat"),"study"); s=saved.study;
require(s.status=="complete","Status","Study is not complete: "+folder);
cfg=s.config; solvers=string(cfg.optimizers(:).'); sizes=unique(cfg.globalNetworkSizes(:).',"stable");
domains=["clps_fixed",repelem(["clps",repmat("global",1,numel(sizes))],numel(solvers))];
ns=[3,repelem([3,sizes],numel(solvers))]; opt=["SEQUENTIAL",repmat(solvers,1,1+numel(sizes))];
plan=table(domains(:),ns(:),opt(:),'VariableNames',{'Domain','NetworkSize','Optimizer'});
require(isequal(plan,s.casePlan) && numel(s.cases)==height(plan),"Plan","Incomplete or inconsistent campaign matrix.");
if production
    require(isequal(solvers,["GA","PSO","ABC"]) && isequal(sizes,[3 5 7 10 25 100]) && ...
        cfg.numberOfRuns==50 && cfg.functionEvaluationBudget==18000 && cfg.populationSize==60 && cfg.baseSeed==1000, ...
        "Production","Unexpected production settings.");
end
saved=load(s.masterDatabaseFile,"database"); master=saved.database;
dem=canonical(master.meta.demSource);
require(isfile(dem),"DEM","Database DEM not found: "+dem);
if expected~="", require(dem==canonical(expected),"DEM","Wrong database DEM: "+dem); end
require(canonical(cfg.ekf.demFile)==dem,"DEM","EKF and database DEM differ.");
summary=readtable(fullfile(folder,"study_summary.csv"),"TextType","string");
require(height(summary)==height(plan),"Summary","Incorrect summary row count.");
audit=table(); runsOut=table(); randomCache=containers.Map('KeyType','double','ValueType','any');
for k=1:height(plan)
    c=s.cases{k}; n=c.networkSize; solver=string(c.optimizer);
    require(c.domain==plan.Domain(k) && n==plan.NetworkSize(k) && solver==plan.Optimizer(k),"Case","Case differs from plan.");
    name=c.domain+"_n"+string(n); if solver~="SEQUENTIAL", name=name+"_"+lower(solver); end
    require(c.name==name,"Case","Unexpected case name."); path=fullfile(folder,name);
    saved=load(fullfile(path,"domain_manifest.mat"),"database"); db=saved.database;
    require(canonical(db.meta.demSource)==dem,"DEM","Case manifest uses wrong DEM: "+name);
    ids=c.masterCandidateIds(:);
    require(numel(ids)==n && numel(unique(ids))==n && all(ids>=1 & ids<=master.meta.numberOfCandidates & ids==fix(ids)),"IDs","Invalid selected IDs: "+name);
    [found,local]=ismember(ids,db.meta.sharedSourceCandidateIds(:));
    require(all(found),"IDs","Selected IDs not in case domain: "+name);
    selected=readtable(fullfile(path,"selected_network.csv"));
    require(isequal(selected.MasterCandidateId(:),ids),"Selection","Selected CSV does not match checkpoint: "+name);
    require(closeEnough(selected.LatitudeDeg,rad2deg(master.candidates.latitudesRad(ids))) && ...
        closeEnough(selected.LongitudeDeg,mod(rad2deg(master.candidates.longitudesRad(ids)),360)),"Coordinates","Selected coordinates differ: "+name);
    [score,details]=optimization.networkObjective(local,db,"information");
    require(details.feasible && closeEnough(score,c.objective) && closeEnough(details.coverageScore,c.coverageScore),"Objective","Independent objective/coverage check failed: "+name);
    count=0; short=0;
    if solver~="SEQUENTIAL"
        r=readtable(fullfile(path,"independent_runs.csv"));
        seeds=(cfg.baseSeed+(0:cfg.numberOfRuns-1)).';
        require(isequal(r.seed,seeds) && numel(c.runObjectives)==numel(seeds),"Runs","Missing or unordered seeds: "+name);
        for j=1:numel(seeds)
            saved=load(fullfile(path,sprintf("seed_%d",seeds(j)),"checkpoint.mat"),"record"); v=saved.record;
            localIds=v.ids(:);
            require(v.seed==seeds(j) && v.requestedFE==cfg.functionEvaluationBudget && ...
                numel(localIds)==n && numel(unique(localIds))==n && all(localIds>=1 & localIds<=db.meta.numberOfCandidates & localIds==fix(localIds)), ...
                "Run","Invalid seed checkpoint: "+name);
            f=v.history.fe(:); h=v.history.bestJ(:);
            require(~isempty(f) && numel(f)==numel(h) && all(diff(f)>0) && f(end)==v.comparisonFE && ...
                v.comparisonFE>0 && v.comparisonFE<=cfg.functionEvaluationBudget && all(diff(h)<=1e-10) && ...
                closeEnough(h(end),v.objective) && closeEnough(v.objective,c.runObjectives(j)) && ...
                closeEnough(v.objective,r.objective(j)) && v.comparisonFE==r.comparisonFE(j) && ...
                v.requestedFE==r.requestedFE(j) && isfinite(v.runtimeSeconds) && v.runtimeSeconds>=0, ...
                "History","Invalid objective/FE history: "+name+" seed "+string(seeds(j)));
            if j==find(c.runObjectives==min(c.runObjectives),1)
                require(isequal(sort(db.meta.sharedSourceCandidateIds(localIds)),sort(ids)),"Best","Best run does not match selected network: "+name);
            end
        end
        require(closeEnough(min(c.runObjectives),c.objective),"Best","Best objective differs from selected score: "+name);
        count=height(r); short=nnz(r.comparisonFE<cfg.functionEvaluationBudget);
        runsOut=[runsOut;table(repmat(name,count,1),r.seed,r.objective,r.comparisonFE,r.runtimeSeconds, ...
            'VariableNames',{'Case','Seed','Objective','FE','RuntimeS'})]; %#ok<AGROW>
    end
    saved=load(fullfile(path,"global_benchmark.mat"),"benchmark"); b=saved.benchmark;
    samples=readtable(fullfile(path,"global_monte_carlo.csv"));
    require(isequal(size(b.masterCandidateIds),[cfg.monteCarloSamples n]) && all(b.masterCandidateIds>=1 & b.masterCandidateIds<=master.meta.numberOfCandidates,"all") && ...
        all(diff(sort(b.masterCandidateIds,2),1,2)>0,"all") && numel(b.objectives)==cfg.monteCarloSamples && ...
        all(isfinite(b.objectives)) && b.seed==cfg.monteCarloSeed && closeEnough(samples.NegativeInformationGain,b.objectives) && ...
        closeEnough(b.selectedObjective,c.objective) && isequal(b.selectedMasterIds(:),ids) && ...
        closeEnough(mean(b.objectives>=b.selectedObjective),c.fractionRandomNoBetter) && ...
        nnz(b.objectives<b.selectedObjective)==c.numberRandomStrictlyBetter,"Benchmark","Invalid random benchmark: "+name);
    for j=1:n
        require(isequal(samples.(sprintf("MasterCandidateId%d",j)),b.masterCandidateIds(:,j)),"Benchmark","Random IDs differ from CSV: "+name);
    end
    if isKey(randomCache,n)
        prior=randomCache(n);
        require(isequal(prior.masterCandidateIds,b.masterCandidateIds) && closeEnough(prior.objectives,b.objectives),"Benchmark","Random baseline differs within network size.");
    else
        randomCache(n)=b;
    end
    saved=load(fullfile(path,"ekf_validation.mat"),"validation"); e=saved.validation;
    require(canonical(e.demSource)==dem && isequal(sort(e.sensorIndices(:)),sort(ids)) && ...
        all(isfinite(e.rmsPositionErrorKm),"all") && all(isfinite(e.rmsVelocityErrorKmS),"all") && ...
        closeEnough(mean(e.rmsPositionErrorKm),c.meanRmsPositionErrorKm) && ...
        closeEnough(mean(e.rmsVelocityErrorKmS),c.meanRmsVelocityErrorKmS) && ...
        closeEnough(mean(e.positionThreeSigmaNormsKm,"all"),c.meanPositionThreeSigmaKm) && ...
        closeEnough(mean(e.velocityThreeSigmaNormsKmS,"all"),c.meanVelocityThreeSigmaKmS),"EKF","EKF metrics or DEM differ: "+name);
    require(summary.name(k)==name && string(summary.domain(k))==c.domain && ...
        string(summary.optimizer(k))==solver && summary.networkSize(k)==n,"Summary","Summary case differs: "+name);
    for metric=["objective","coverageScore","meanRmsPositionErrorKm","meanRmsVelocityErrorKmS", ...
            "meanPositionThreeSigmaKm","meanVelocityThreeSigmaKmS","fractionRandomNoBetter"]
        values=summary.(metric);
        require(closeEnough(values(k),c.(metric)),"Summary","Summary metric differs: "+name+" "+metric);
    end
    audit=[audit;table(name,count,short,abs(score-c.objective),true,'VariableNames',{'Case','Runs','ShortFERuns','ObjectiveError','Passed'})]; %#ok<AGROW>
    fprintf("Verified %s | %s | %d runs\n",folder,name,count);
end
end

function same=closeEnough(a,b)
same=isequal(size(a),size(b)) && all(isfinite(a),"all") && all(isfinite(b),"all") && ...
    all(abs(a-b)<=1e-8*max(1,abs(b)),"all");
end

function require(ok,id,message)
if ~ok, error("fullStudy:"+id,"%s",message); end
end

function path=canonical(path)
path=string(java.io.File(char(path)).getCanonicalPath());
end

function plotComparison(T,out)
fig=figure("Visible","off","Color","w","Units","inches","Position",[.5 .5 7 5.5]);
cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,2,2,"TileSpacing","loose","Padding","loose");
fields=["Best","Coverage","PositionRmseM","VelocityRmseMmS"];
labels=["Negative information gain","Coverage","Position RMSE (m)","Velocity RMSE (mm/s)"];
colors=[.12 .36 .65;.85 .37 .12;.19 .55 .32]; solvers=["GA","PSO","ABC"];
for k=1:4
    ax=nexttile(layout); hold(ax,"on"); handles=gobjects(6,1);
    for j=1:3
        t=sortrows(T(T.Domain=="global" & T.Optimizer==solvers(j),:),"NetworkSize");
        handles(2*j-1)=plot(ax,t.NetworkSize,t.("Synthetic"+fields(k)),"o--","Color",colors(j,:),"LineWidth",1);
        handles(2*j)=plot(ax,t.NetworkSize,t.("Full"+fields(k)),"s-","Color",colors(j,:),"LineWidth",1);
    end
    xlabel(ax,"Number of observers"); ylabel(ax,labels(k)); grid(ax,"on"); set(ax,"FontSize",9,"FontName","Arial");
end
lg=legend(handles,["GA synthetic","GA full","PSO synthetic","PSO full","ABC synthetic","ABC full"],"NumColumns",3,"Box","off");
lg.Layout.Tile="south";
setappdata(fig,"ManuscriptTypographyFinalized",true);
exportManuscriptFigure(fig,fullfile(out,"full_resolution_comparison.eps"),7,5.5,true);
end
