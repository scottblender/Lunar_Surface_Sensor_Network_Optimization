function study = runRevisedPaperStudy(config)
% RUNREVISEDPAPERSTUDY - Three-domain selection, matched global MC and post-search EKFs.
% Supply paperStudyConfiguration(...). Completed runs and cases can be resumed.
arguments
    config (1,1) struct
end
required=["masterDatabaseFile","outputDirectory","globalNetworkSizes","sideOrder", ...
    "functionEvaluationBudget","numberOfRuns","populationSize", ...
    "baseSeed","useParallel","monteCarloSamples","monteCarloSeed","ekf","makePlots"];
assert(all(isfield(config,cellstr(required))) && (isfield(config,"optimizers") || isfield(config,"optimizer")),"runRevisedPaperStudy:Config", ...
    "Start with paperStudyConfiguration and review all study settings.");
if isfield(config,"optimizer")
    % Preserve configurations that explicitly request one solver.
    config.optimizers=config.optimizer;
end
config.optimizers=unique(upper(string(config.optimizers(:).')),"stable");
assert(~isempty(config.optimizers) && all(ismember(config.optimizers,["GA","SURROGATE","PSO","ABC"])), ...
    "runRevisedPaperStudy:Optimizers","Select GA, SURROGATE, PSO or ABC.");
if ~isfield(config,"objectiveBackend"), config.objectiveBackend="cpu"; end
if ~isfield(config,"resume"), config.resume=false; end
if ~isfield(config,"validateOnly"), config.validateOnly=false; end
revisedOnly=isfield(config,"clpsRevisedOnly") && config.clpsRevisedOnly;
finalizeOnly=isfield(config,"finalizeOnly") && config.finalizeOnly;
assert(~finalizeOnly || revisedOnly,"runRevisedPaperStudy:FinalizeScope","FinalizeOnly is for revised CLPS.");
if revisedOnly
    assert(all(ismember(config.optimizers,["GA","PSO","ABC"])), ...
        "runRevisedPaperStudy:RevisedOptimizers","Revised CLPS supports GA, PSO and ABC only.");
end
prefix="";
if revisedOnly
    assert(isempty(config.globalNetworkSizes) && isfield(config,"neighborhoodSiteIds"), ...
        "runRevisedPaperStudy:RevisedScope","Revised CLPS requires pinned anchors and no global cases.");
    prefix="clps_revised_";
end
config.objectiveBackend=lower(string(config.objectiveBackend));
assert(isscalar(config.objectiveBackend) && ismember(config.objectiveBackend,["gpu","cpu"]), ...
    "runRevisedPaperStudy:Backend","Choose gpu or cpu.");
assert(config.objectiveBackend~="gpu" || ~config.useParallel, ...
    "runRevisedPaperStudy:Parallel","GPU mode uses one MATLAB process.");
for field=["resume","validateOnly","useParallel"]
    validateattributes(config.(field),{'logical'},{'scalar'});
end
validateattributes(config.populationSize,{'numeric'},{'scalar','integer','>=',2,'finite'});
validateattributes(config.baseSeed,{'numeric'},{'scalar','integer','nonnegative','finite'});
% An empty global size list runs only the fixed and neighborhood CLPS cases.
if ~isempty(config.globalNetworkSizes)
    validateattributes(config.globalNetworkSizes,{'numeric'},{'vector','integer','positive','finite'});
end
validateattributes(config.monteCarloSamples,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(config.numberOfRuns,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(config.functionEvaluationBudget,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(config.makePlots,{'logical'},{'scalar'});
assert(config.baseSeed+config.numberOfRuns-1<=4294967295, ...
    "runRevisedPaperStudy:Seeds","Seed range exceeds uint32.");
assert(~any(ismember(config.optimizers,["GA","PSO"])) || ...
    (config.functionEvaluationBudget>=config.populationSize && ...
    mod(config.functionEvaluationBudget,config.populationSize)==0), ...
    "runRevisedPaperStudy:Budget","GA and PSO budgets must be positive multiples of population size.");
assert(~ismember("ABC",config.optimizers) || ...
    (mod(config.populationSize,2)==0 && config.functionEvaluationBudget>=config.populationSize/2), ...
    "runRevisedPaperStudy:ABCBudget","ABC requires an even colony and a budget covering its initial food sources.");
config.masterDatabaseFile=canonicalPath(config.masterDatabaseFile);
config.outputDirectory=canonicalPath(config.outputDirectory);
assert(isfile(config.masterDatabaseFile),"runRevisedPaperStudy:Database","Build the paper_shared master database first.");
saved=load(config.masterDatabaseFile,"database"); master=saved.database;
% A comparison can pin the original three centers, including its polar proxy.
pinnedSites=strings(0,1);
if isfield(config,"neighborhoodSiteIds")
    pinnedSites=string(config.neighborhoodSiteIds(:));
    assert(numel(pinnedSites)==3 && numel(unique(pinnedSites))==3, ...
        "runRevisedPaperStudy:Anchors","Supply three distinct original CLPS SiteIds.");
end
[views,polarSelection]=derivePaperDomains(master,pinnedSites);
if ~isempty(pinnedSites) && ~revisedOnly
    [found,columns]=ismember(pinnedSites,polarSelection.activeSites.SiteId);
    assert(all(found),"runRevisedPaperStudy:Anchors","Original CLPS SiteIds are missing.");
    membership=views.global.config.domainComparison.anchorMembership(:,columns);
    views.clps_fixed=optimization.createPaperDomainView(master, ...
        polarSelection.anchorMasterIds(columns),"clps_fixed",membership,polarSelection.activeSites(columns,:));
end
sizes=unique(config.globalNetworkSizes(:).',"stable");
assert(all(sizes<=views.global.meta.numberOfCandidates),"runRevisedPaperStudy:Size","Global network exceeds candidate count.");
demFile=string(master.meta.demSource);
if isfield(config.ekf,"demFile") && strlength(string(config.ekf.demFile))>0, demFile=string(config.ekf.demFile); end
assert(isfile(demFile),"runRevisedPaperStudy:Dem","Post-processing requires the master DEM or an explicit EKF DEM.");
config.ekf.demFile=canonicalPath(demFile);
domains=["clps_fixed",repelem(["clps",repmat("global",1,numel(sizes))],numel(config.optimizers))];
caseSizes=[3,repelem([3,sizes],numel(config.optimizers))];
solvers=["SEQUENTIAL",repmat(config.optimizers,1,1+numel(sizes))];
if revisedOnly
    domains=domains(2:end); caseSizes=caseSizes(2:end); solvers=solvers(2:end);
end
optimizedCases=nnz(solvers~="SEQUENTIAL");
casePlan=table(domains(:),caseSizes(:),solvers(:),'VariableNames',{'Domain','NetworkSize','Optimizer'});
fprintf("Paper study | %d optimized cases | %d independent runs per case | FE %d | %s\n", ...
    optimizedCases,config.numberOfRuns,config.functionEvaluationBudget,config.objectiveBackend);
if ~finalizeOnly && any(config.optimizers~="ABC")
    assert(~isempty(ver('globaloptim')),"runRevisedPaperStudy:Toolbox","Global Optimization Toolbox is required.");
end
if ~finalizeOnly && config.objectiveBackend=="gpu"
    assert(~isempty(ver('parallel')) && canUseGPU,"runRevisedPaperStudy:GPU","A supported NVIDIA GPU is required.");
    assert(master.meta.measurementJacobianStorage=="on_demand", ...
        "runRevisedPaperStudy:Storage","GPU mode requires an on_demand database.");
end
% Revised neighborhood searches use exactly the saved centers, without
% re-running the fixed-site selection or generating any fixed-site result.
if revisedOnly
    [found,anchorColumns]=ismember(pinnedSites,polarSelection.activeSites.SiteId);
    assert(all(found),"runRevisedPaperStudy:Anchors","An original center is missing.");
    selectedAnchorIds=polarSelection.anchorMasterIds(anchorColumns);
    fixed=struct(); sequentialStages=table();
else
    fixed=runFixedClpsSequential(views.clps_fixed,string(config.sideOrder));
    selectedAnchorIds=views.clps_fixed.meta.sharedSourceCandidateIds(fixed.selectionOrder);
    [found,anchorColumns]=ismember(selectedAnchorIds,polarSelection.anchorMasterIds);
    assert(all(found),"runRevisedPaperStudy:Anchors","A sequential site is missing from the active anchor list.");
end
neighborhoodAnchors=polarSelection.activeSites(anchorColumns,:);
neighborhoodAnchors.MasterCandidateId=selectedAnchorIds(:);
membership=views.global.config.domainComparison.anchorMembership(:,anchorColumns);
views.clps=optimization.createPaperDomainView(master,find(any(membership,2)), ...
    "clps",membership,neighborhoodAnchors);
[found,clpsProbe]=ismember(selectedAnchorIds,views.clps.meta.sharedSourceCandidateIds);
assert(all(found) && optimization.canAssignDistinctAnchors( ...
    views.clps.config.domainComparison.anchorMembership(clpsProbe,:)), ...
    "runRevisedPaperStudy:Anchors","The sequential anchors cannot form a feasible neighborhood network.");
if revisedOnly
    fprintf("Original CLPS neighborhood centers (fixed selection not rerun):\n");
    disp(neighborhoodAnchors);
else
    sequentialStages=table((1:3).',fixed.sideOrder(:),neighborhoodAnchors.SiteId, ...
        selectedAnchorIds(:),fixed.stageObjectives(:), ...
        'VariableNames',{'Stage','Side','SiteId','MasterCandidateId','Objective'});
    fprintf("Sequential CLPS selections and neighborhood centers:\n");
    disp(sequentialStages);
end
if config.validateOnly
    studyIdentity(config,master);
    disp(casePlan);
    study=struct("status","validated","config",config,"casePlan",casePlan, ...
        "plannedRuns",optimizedCases*config.numberOfRuns, ...
        "sequentialStages",sequentialStages,"neighborhoodAnchors",neighborhoodAnchors);
    return
end
out=config.outputDirectory;
studyFile=fullfile(out,prefix+"study.mat");
identity=studyIdentity(config,master);
if isfolder(out)
    if isfile(studyFile)
        assert(config.resume,"runRevisedPaperStudy:OutputExists","Choose a new output directory or enable resume.");
    elseif revisedOnly
        % Existing original study files are allowed, but never adopt
        % orphaned revised case folders or revised campaign artifacts.
        assert(isempty(dir(fullfile(out,prefix+"*"))), ...
            "runRevisedPaperStudy:UnownedOutput","Revised outputs exist without their checkpoint.");
    else
        assert(config.resume,"runRevisedPaperStudy:OutputExists","Choose a new output directory or enable resume.");
        error("runRevisedPaperStudy:UnownedOutput","Output directory has no study checkpoint.");
    end
else
    assert(~isfile(out),"runRevisedPaperStudy:OutputExists","Output path is a file.");
    mkdir(out);
end
lockPath=fullfile(out,prefix+"study.lock");
lock=java.io.File(char(lockPath));
assert(lock.createNewFile(),"runRevisedPaperStudy:Locked","A running study or stale study.lock owns this directory.");
lockCleanup=onCleanup(@()delete(lockPath)); %#ok<NASGU>
rngState=rng;
rngCleanup=onCleanup(@()rng(rngState)); %#ok<NASGU>
if isfile(studyFile)
    saved=load(studyFile,"study");
    study=saved.study;
    assert(isfield(study,"identity") && (isequaln(study.identity,identity) || ...
        (revisedOnly && compatibleRevisedCheckpoint(study.identity,identity))), ...
        "runRevisedPaperStudy:ResumeMismatch","The study inputs, settings or code changed. Use a new directory.");
    if revisedOnly
        % Keep only a verified prefix of the current three-case plan. An
        % interrupted post-processing step can be regenerated from seed files.
        keep=0;
        for index=1:min(numel(study.cases),height(casePlan))
            current=study.cases{index};
            if ~verifyCompletedCase(current,config,solvers(index)), break; end
            keep=index;
            fprintf("Verified completed case: %s (%d runs).\n",current.name,config.numberOfRuns);
        end
        study.cases=study.cases(1:keep);
        study.config=config; study.identity=identity; study.casePlan=casePlan;
    elseif study.status=="complete"
        return
    end
else
    study=struct("version","revised_paper_study_v2","status","running", ...
        "config",config,"masterDatabaseFile",config.masterDatabaseFile, ...
        "identity",identity,"casePlan",casePlan,"polarSelection",polarSelection, ...
        "fixedSelection",fixed,"sequentialStages",sequentialStages, ...
        "neighborhoodAnchors",neighborhoodAnchors,"cases",{{}},"gpuMetadata",struct());
end
if finalizeOnly
    for index=1:height(casePlan)
        folder=fullfile(out,"clps_revised_n3_"+lower(solvers(index)));
        assert(allSeedCheckpoints(folder,config),"runRevisedPaperStudy:MissingRuns", ...
            "Incomplete seed checkpoints for %s. Run without -FinalizeOnly to finish missing runs.",solvers(index));
    end
end
study.status="running";
saveStudyCheckpoint(studyFile,"study",study);
cache=struct();
objectiveOverride=[];
preparedDomain="";
try
    writetable(casePlan,fullfile(out,prefix+"case_plan.csv"));
    if ~revisedOnly
        writetable(polarSelection.comparison,fullfile(out,"polar_visibility_comparison.csv"));
        writetable(polarSelection.activeSites,fullfile(out,"active_clps_anchors.csv"));
        writetable(sequentialStages,fullfile(out,"sequential_stages.csv"));
    end
    if revisedOnly
        writetable(neighborhoodAnchors,fullfile(out,prefix+"neighborhood_anchors.csv"));
    else
        writetable(neighborhoodAnchors,fullfile(out,"clps_neighborhood_anchors.csv"));
    end
    for index=1:numel(study.cases)
        current=study.cases{index};
        key=sprintf("n%d",current.networkSize);
        if ~isfield(cache,key)
            saved=load(fullfile(current.folder,"global_benchmark.mat"),"benchmark");
            cache.(key)=saved.benchmark;
        end
    end
    for index=numel(study.cases)+1:height(casePlan)
        domain=domains(index); n=caseSizes(index); solver=solvers(index);
        name=sprintf("%s_n%d",domain,n);
        if revisedOnly, name=sprintf("clps_revised_n%d",n); end
        if solver~="SEQUENTIAL", name=name+"_"+lower(solver); end
        fprintf("\nCase %d of %d | %s\n",index,height(casePlan),name);
        folder=fullfile(out,name);
        if ~isfolder(folder), mkdir(folder); end
        db=views.(domain);
        db.study.networkSizes=n; db.config.study.networkSizes=n;
        databaseFile=fullfile(folder,"domain_manifest.mat");
        if ~isfile(databaseFile), saveStudyCheckpoint(databaseFile,"database",db); end
        if solver=="SEQUENTIAL"
            localIds=fixed.sensorIndices; objective=fixed.objective;
            runObjectives=objective;
        else
            if config.objectiveBackend=="gpu" && domain~=preparedDomain && ~allSeedCheckpoints(folder,config)
                objectiveOverride=[]; % Release the prior view before allocating the next one.
                if domain=="clps"
                    probeNetworks={clpsProbe(:).'};
                    gpuSizes=3;
                else
                    gpuSizes=sizes;
                    probeNetworks=arrayfun(@(count) 1:count,sizes,'UniformOutput',false);
                end
                [objectiveOverride,metadata]=createBatchedInformationObjective(db,"gpu",config.populationSize,gpuSizes);
                for probe=probeNetworks
                    expected=optimization.networkObjective(probe{1},db,"information");
                    observed=objectiveOverride(probe{1});
                    assert(abs(expected-observed)<=1e-8*max(1,abs(expected)), ...
                        "gpuInformation:Agreement","GPU warm-up differs from the CPU objective for %s.",domain);
                end
                study.gpuMetadata.(domain)=metadata;
                preparedDomain=domain;
            end
            [localIds,objective,runObjectives]=runPaperSearchCase(config,databaseFile,folder,name, ...
                solver,n,objectiveOverride);
        end
        physicalIds=db.meta.sharedSourceCandidateIds(localIds);
        [present,globalIds]=ismember(physicalIds,views.global.meta.sharedSourceCandidateIds);
        assert(all(present),"runRevisedPaperStudy:Mapping","Selected network missing from global dataset.");
        [matchedObjective,diagnostics]=optimization.networkObjective(globalIds,views.global,"information");
        tolerance=1e-10;
        if solver~="SEQUENTIAL" && config.objectiveBackend=="gpu", tolerance=1e-8; end
        assert(diagnostics.feasible && abs(objective-matchedObjective)<=tolerance*max(1,abs(objective)), ...
            "runRevisedPaperStudy:Mismatch","Domain and global objective evaluations differ.");
        key=sprintf("n%d",n);
        if ~isfield(cache,key)
            cache.(key)=benchmarkGlobalNetworks(views.global,n,config.monteCarloSamples,config.monteCarloSeed,physicalIds);
        end
        benchmark=cache.(key);
        benchmark.selectedMasterIds=physicalIds;
        benchmark.selectedObjective=matchedObjective;
        benchmark.fractionRandomNoBetter=mean(benchmark.objectives>=matchedObjective);
        benchmark.numberRandomStrictlyBetter=nnz(benchmark.objectives<matchedObjective);
        % Always use the global physical IDs for common per-site measurement noise.
        validation=optimization.validateNetworkEkf(views.global,globalIds,config.ekf);
        assert(all(isfinite(validation.rmsPositionErrorKm)) && ...
            all(isfinite(validation.positionThreeSigmaNormsKm),"all"), ...
            "runRevisedPaperStudy:Ekf","Post-processing produced nonfinite metrics.");
        [~,anchorAssignment]=optimization.canAssignDistinctAnchors(db.config.domainComparison.anchorMembership(localIds,:));
        if domain~="clps", anchorAssignment=zeros(n,1); end
        selected=table(physicalIds(:),db.candidates.latitudesRad(localIds)*180/pi, ...
            mod(db.candidates.longitudesRad(localIds)*180/pi,360),anchorAssignment, ...
            'VariableNames',{'MasterCandidateId','LatitudeDeg','LongitudeDeg','AnchorAssignment'});
        writetable(selected,fullfile(folder,"selected_network.csv"));
        sampleTable=table((1:benchmark.numberOfSamples).',benchmark.objectives, ...
            'VariableNames',{'Sample','NegativeInformationGain'});
        for sensor=1:n, sampleTable.(sprintf("MasterCandidateId%d",sensor))=benchmark.masterCandidateIds(:,sensor); end
        writetable(sampleTable,fullfile(folder,"global_monte_carlo.csv"));
        save(fullfile(folder,"global_benchmark.mat"),"benchmark","-v7.3");
        save(fullfile(folder,"ekf_validation.mat"),"validation","-v7.3");
        current=struct("name",string(name),"domain",domain,"optimizer",solver,"networkSize",n, ...
            "masterCandidateIds",physicalIds,"objective",matchedObjective,"runObjectives",runObjectives, ...
            "coverageScore",diagnostics.coverageScore, ...
            "coverageByObject",diagnostics.coverageByObject, ...
            "meanRmsPositionErrorKm",mean(validation.rmsPositionErrorKm), ...
            "meanRmsVelocityErrorKmS",mean(validation.rmsVelocityErrorKmS), ...
            "meanPositionThreeSigmaKm",mean(validation.positionThreeSigmaNormsKm,"all"), ...
            "meanVelocityThreeSigmaKmS",mean(validation.velocityThreeSigmaNormsKmS,"all"), ...
            "fractionRandomNoBetter",benchmark.fractionRandomNoBetter, ...
            "numberRandomStrictlyBetter",benchmark.numberRandomStrictlyBetter, ...
            "folder",folder);
        study.cases{end+1}=current;
        saveStudyCheckpoint(studyFile,"study",study);
    end
    rows=vertcat(study.cases{:});
    summary=struct2table(rmfield(rows,["masterCandidateIds","runObjectives","coverageByObject"]));
    writetable(summary,fullfile(out,prefix+"study_summary.csv"));
    study.summary=summary;
    if config.makePlots, plotRevisedPaperStudy(study); end
    assert(numel(study.cases)==height(casePlan),"runRevisedPaperStudy:Incomplete","Case plan not completed.");
    if revisedOnly
        for index=1:height(casePlan)
            assert(verifyCompletedCase(study.cases{index},config,solvers(index)), ...
                "runRevisedPaperStudy:Incomplete","Case verification failed: %s",solvers(index));
        end
        fprintf("Verified all %d revised CLPS cases and %d independent runs.\n",height(casePlan),optimizedCases*config.numberOfRuns);
    end
    for field=["failureIdentifier","failureMessage"]
        if isfield(study,field), study=rmfield(study,field); end
    end
    study.status="complete";
    saveStudyCheckpoint(studyFile,"study",study);
catch err
    study.status="failed"; study.failureIdentifier=string(err.identifier); study.failureMessage=string(err.message);
    saveStudyCheckpoint(studyFile,"study",study);
    rethrow(err);
end
end

function path = canonicalPath(path)
path=string(java.io.File(char(path)).getCanonicalPath());
end

function identity = studyIdentity(config,master)
% Resume only against the same configuration, frozen inputs and implementation.
root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
sources=[dir(fullfile(root,"src","**","*.m"));dir(fullfile(root,"scripts","**","*.m"))];
paths=[config.masterDatabaseFile;config.ekf.demFile; ...
    string(fullfile({sources.folder},{sources.name})).'];
if isfield(master.visibility,"candidateChunks")
    paths=[paths;string({master.visibility.candidateChunks.filePath}).'];
end
paths=sort(paths);
metadata=cell(numel(paths),1);
for k=1:numel(paths)
    info=dir(paths(k));
    assert(isscalar(info) && ~info.isdir,"runRevisedPaperStudy:Input","Missing input: %s",paths(k));
    metadata{k}={paths(k),info.bytes,info.datenum};
end
exclude=["resume","validateOnly"];
if isfield(config,"finalizeOnly"), exclude(end+1)="finalizeOnly"; end
identity=struct("config",rmfield(config,exclude),"files",{metadata});
end

function ok=compatibleRevisedCheckpoint(old,new)
% Explicit migration for removal of SURROGATE and completion auditing.
% Scientific inputs and all other MATLAB source metadata must still match.
ok=false;
if ~isfield(old,"config") || ~isfield(old,"files"), return; end
prior=old.config;
if ~isfield(prior,"optimizers") || ~any(prior.optimizers=="SURROGATE"), return; end
prior.optimizers=prior.optimizers(prior.optimizers~="SURROGATE");
if ~isequaln(prior,new.config), return; end
allowed=["runRevisedPaperStudy.m","run_paper_study_entry.m"];
oldPaths=string(cellfun(@(v)char(v{1}),old.files,"UniformOutput",false));
newPaths=string(cellfun(@(v)char(v{1}),new.files,"UniformOutput",false));
oldKeep=~endsWith(oldPaths,allowed(1)) & ~endsWith(oldPaths,allowed(2));
newKeep=~endsWith(newPaths,allowed(1)) & ~endsWith(newPaths,allowed(2));
ok=isequaln(old.files(oldKeep),new.files(newKeep));
end

function ok=allSeedCheckpoints(folder,config)
ok=true;
for seed=config.baseSeed+(0:config.numberOfRuns-1)
    if ~isfile(fullfile(folder,sprintf("seed_%d",seed),"checkpoint.mat"))
        ok=false; return
    end
end
end

function ok=verifyCompletedCase(current,config,solver)
% Do not trust a completed flag alone: confirm case outputs and every seed.
ok=false;
name="clps_revised_n3_"+lower(solver);
folder=fullfile(config.outputDirectory,name);
try
    if string(current.name)~=name || string(current.optimizer)~=solver || ...
        current.networkSize~=3 || string(current.domain)~="clps" || ...
        ~isfinite(current.objective) || ~allSeedCheckpoints(folder,config), return; end
    required=["domain_manifest.mat","independent_runs.csv","selected_network.csv", ...
        "global_benchmark.mat","global_monte_carlo.csv","ekf_validation.mat"];
    if ~all(isfile(fullfile(folder,required))), return; end
    runs=readtable(fullfile(folder,"independent_runs.csv"));
    seeds=(config.baseSeed+(0:config.numberOfRuns-1)).';
    if height(runs)~=config.numberOfRuns || ~isequal(runs.seed,seeds) || ...
        ~isequal(runs.requestedFE,repmat(config.functionEvaluationBudget,numel(seeds),1)) || ...
        any(~isfinite(runs.objective)) || numel(current.runObjectives)~=numel(seeds), return; end
    for j=1:numel(seeds)
        saved=load(fullfile(folder,sprintf("seed_%d",seeds(j)),"checkpoint.mat"),"record");
        record=saved.record;
        if record.seed~=seeds(j) || record.requestedFE~=config.functionEvaluationBudget || ...
            ~isfinite(record.objective) || numel(record.ids)~=3 || numel(unique(record.ids))~=3 || ...
            record.objective~=current.runObjectives(j) || ...
            abs(record.objective-runs.objective(j))>1e-10*max(1,abs(record.objective)), return; end
    end
    selected=readtable(fullfile(folder,"selected_network.csv"));
    if height(selected)~=3 || ~isequal(selected.MasterCandidateId(:),current.masterCandidateIds(:)), return; end
    saved=load(fullfile(folder,"ekf_validation.mat"),"validation");
    if isempty(saved.validation.rmsPositionErrorKm) || ~all(isfinite(saved.validation.rmsPositionErrorKm),"all") || ...
        ~all(isfinite(saved.validation.positionThreeSigmaNormsKm),"all"), return; end
    saved=load(fullfile(folder,"global_benchmark.mat"),"benchmark");
    if numel(saved.benchmark.objectives)~=config.monteCarloSamples || ...
        ~all(isfinite(saved.benchmark.objectives)), return; end
    samples=readtable(fullfile(folder,"global_monte_carlo.csv"));
    if height(samples)~=config.monteCarloSamples, return; end
    ok=true;
catch
    % Incomplete/corrupt post-processing must be regenerated, not declared done.
end
end

function [ids,objective,objectives] = runPaperSearchCase(config,databaseFile,folder,name,solver,n,override)
options=struct("databaseFile",databaseFile,"optimizer",solver,"networkSize",n, ...
    "objectiveMode","information","functionEvaluationBudget",config.functionEvaluationBudget, ...
    "numberOfRuns",1,"populationSize",config.populationSize,"useParallel",config.useParallel, ...
    "display","off","quiet",true,"studyName",name);
if ~isempty(override)
    options.useVectorizedObjective=solver~="SURROGATE";
    options.objectiveAgreementTolerance=1e-8;
end
if isfield(config,"abcLimit"), options.abcLimit=config.abcLimit; end
records=cell(config.numberOfRuns,1);
for index=1:config.numberOfRuns
    seed=config.baseSeed+index-1;
    runFolder=fullfile(folder,sprintf("seed_%d",seed));
    checkpoint=fullfile(runFolder,"checkpoint.mat");
    fprintf("Run %d of %d | Seed %d",index,config.numberOfRuns,seed);
    if isfile(checkpoint)
        saved=load(checkpoint,"record");
        record=saved.record;
        assert(record.seed==seed && record.requestedFE==config.functionEvaluationBudget && ...
            isfinite(record.objective) && numel(record.ids)==n, ...
            "runRevisedPaperStudy:RunCheckpoint","Invalid existing run checkpoint: %s",checkpoint);
        records{index}=record;
        fprintf(" | Reused\n");
        continue
    end
    assert(~isfield(config,"finalizeOnly") || ~config.finalizeOnly, ...
        "runRevisedPaperStudy:MissingRuns","FinalizeOnly cannot start new optimizer runs.");
    fprintf("\n");
    if isfolder(runFolder)
        archive=fullfile(folder,"interrupted");
        if ~isfolder(archive), mkdir(archive); end
        [ok,message]=movefile(runFolder,tempname(archive));
        assert(ok,"runRevisedPaperStudy:Archive","Cannot archive interrupted run: %s",message);
    end
    mkdir(runFolder);
    options.baseSeed=seed;
    options.outputDirectory=fullfile(runFolder,"optimization");
    state=runGlobalOptimization(options,override);
    run=state.runStates{1};
    record=struct("seed",run.seed,"ids",run.bestSensorIndices,"objective",run.bestObjective, ...
        "requestedFE",run.functionEvaluationBudget,"comparisonFE",run.searchFunctionEvaluations, ...
        "rawFE",run.solverFunctionEvaluations,"runtimeSeconds",run.runtimeSeconds,"history",run.history);
    saveStudyCheckpoint(checkpoint,"record",record);
    records{index}=record;
end
records=vertcat(records{:});
objectives=[records.objective].';
[objective,best]=min(objectives);
ids=records(best).ids;
writetable(struct2table(rmfield(records,["ids","history"])),fullfile(folder,"independent_runs.csv"));
end

function saveStudyCheckpoint(path,field,value)
temp=string(tempname(fileparts(path)))+".mat";
payload=struct();
payload.(field)=value;
save(temp,"-struct","payload","-v7.3");
[ok,message]=movefile(temp,path,"f");
assert(ok,"runRevisedPaperStudy:Checkpoint","Cannot commit checkpoint: %s",message);
end
