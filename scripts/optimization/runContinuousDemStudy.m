function report=runContinuousDemStudy(options)
% Paired global three-sensor PSO: 50 runs x 18000 FE per DEM by default.
% Reuses full LOLA discrete PSO; reruns synthetic discrete PSO under the common LOLA prior.
arguments
    options.FullStudy (1,1) string = "results/paper_study_full_resolution"
    options.SyntheticStudy (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.FullDem (1,1) string = "data/Full_Resolution_DEM.mat"
    options.SyntheticDem (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    options.OutputDirectory (1,1) string = "results/continuous_dem_common_prior"
    options.Runs (1,1) double {mustBeInteger,mustBePositive} = 50
    options.Budget (1,1) double {mustBeInteger,mustBePositive} = 18000
    options.PreflightOnly (1,1) logical = false
    options.Backend (1,1) string {mustBeMember(options.Backend,["gpu","cpu"])} = "gpu"
    options.BatchSize (1,1) double {mustBeInteger,mustBePositive} = 60
end
folders=[options.FullStudy options.SyntheticStudy]; demFiles=[options.FullDem options.SyntheticDem];
names=["LOLA","Synthetic"]; out=options.OutputDirectory;
if ~isfolder(out), mkdir(out); end
db=cell(1,2); dem=cell(1,2); cases=cell(1,2); studies=cell(1,2);
discrete={cell(1,options.Runs),cell(1,options.Runs)};
objectives=cell(1,2);
benchmarks=table();
priorEffects=table(); nativePriorSame=true; syntheticView=[];
priorSource=struct();
for d=1:2
    a=load(fullfile(folders(d),"study.mat"),"study"); s=a.study; studies{d}=s;
    if s.status~="complete", error("continuous:Incomplete","Discrete campaign incomplete: %s",folders(d)); end
    idx=find(s.casePlan.Domain=="global" & s.casePlan.NetworkSize==3 & s.casePlan.Optimizer=="PSO");
    if numel(idx)~=1, error("continuous:Case","Missing unique global n3 PSO case."); end
    cases{d}=s.cases{idx};
    a=load(s.config.masterDatabaseFile,"database"); db{d}=a.database;
    actual=string(java.io.File(char(db{d}.meta.demSource)).getCanonicalPath());
    expected=string(java.io.File(char(demFiles(d))).getCanonicalPath());
    if actual~=expected, error("continuous:DEM","Database DEM mismatch: %s vs %s",actual,expected); end
    [dem{d},~]=digitalElevationModel.loadTriaxialLunarDem(demFiles(d),db{d}.config.moon.radiusKm);
    if options.Runs>s.config.numberOfRuns || options.Budget>s.config.functionEvaluationBudget || ...
            mod(options.Budget,s.config.populationSize)~=0 || options.Budget<=s.config.populationSize
        error("continuous:Protocol","Runs/budget must fit baseline and budget must exceed one whole swarm.");
    end
    a=load(fullfile(folders(d),cases{d}.name,"domain_manifest.mat"),"database"); candidates=a.database.candidates;
    if ~isequaln(a.database.prior.initialCovariances,db{d}.prior.initialCovariances)
        error("continuous:ManifestPrior","Saved domain and master initial covariances disagree.");
    end
    if d==2, syntheticView=a.database; end
    for j=1:options.Runs
        seed=s.config.baseSeed+j-1;
        a=load(fullfile(folders(d),cases{d}.name,sprintf("seed_%d",seed),"checkpoint.mat"),"record");
        rr=a.record; ids=rr.ids(:);
        % A shortened smoke run cannot recover the intermediate discrete coordinates.
        rr.xy=[candidates.latitudesRad(ids),candidates.longitudesRad(ids)];
        discrete{d}{j}=rr;
    end
    ids=cases{d}.masterCandidateIds(:);
    xy=[db{d}.candidates.latitudesRad(ids),db{d}.candidates.longitudesRad(ids)];
    tic; native=optimization.continuousInformationObjective(reshape(xy.',1,[]),db{d},dem{d}); elapsed=toc;
    frozen=optimization.networkObjective(ids,db{d},"information");
    fprintf("%s exact-grid check: continuous %.10f discrete %.10f; %.3f seconds/FE\n",names(d),native,frozen,elapsed);
    if abs(native-frozen)>1e-5*max(1,abs(frozen))
        error("continuous:Parity","Continuous evaluation disagrees with the discrete objective at identical coordinates.");
    end
    if d==1
        priorSource=struct("file",string(s.config.masterDatabaseFile),"covariance",db{1}.prior.initialCovariances);
    else
        nativePriorSame=isequaln(db{1}.prior.initialCovariances,db{2}.prior.initialCovariances);
        % Control only the initial covariance; all trajectory/terrain data stay native.
        db{2}.prior.initialCovariances=db{1}.prior.initialCovariances;
        syntheticView.prior.initialCovariances=db{1}.prior.initialCovariances;
    end
    controlled=optimization.networkObjective(ids,db{d},"information");
    controlledContinuous=optimization.continuousInformationObjective(reshape(xy.',1,[]),db{d},dem{d});
    if abs(controlled-controlledContinuous)>1e-8*max(1,abs(controlled))
        error("continuous:CommonPriorParity","Exact-grid mismatch under common prior.");
    end
    priorEffects=[priorEffects;table(names(d),native,controlled,controlled-native, ...
        'VariableNames',{'DEM','NativePriorJ','CommonPriorJ','DeltaJ'})];
    fprintf("%s common-LOLA-prior score at existing selected sites: %.10f (delta %.10f)\n",names(d),controlled,controlled-native);
    if options.Backend=="gpu"
        g=gpuDevice; fprintf("GPU: %s\n",g.Name);
        objectives{d}=createContinuousGpuObjective(db{d},dem{d},options.BatchSize);
        % Compare exact grid, off-grid, seam and near-pole cases.
        z=reshape(xy.',1,[]);
        samples=[z; z+[1e-4,-2e-4,-1e-4,2e-4,2e-4,1e-4]; ...
            deg2rad([89.9,179.99,-89.8,-179.99,0,0.01]); ...
            deg2rad([23.4,-45.6,-12.3,150.7,67.8,-100.1])];
        samples(:,1:2:end)=max(-pi/2,min(pi/2,samples(:,1:2:end)));
        ref=zeros(size(samples,1),1); tt=tic;
        for k=1:size(samples,1)
            ref(k)=optimization.continuousInformationObjective(samples(k,:),db{d},dem{d});
        end
        cpuSeconds=toc(tt)/size(samples,1);
        gpu=objectives{d}(samples); % Includes first-use kernel compilation, excluded from timing.
        maxError=max(abs(ref-gpu));
        if maxError>1e-8*max(1,max(abs(ref)))
            error("continuous:GPUParity","GPU CPU mismatch: maximum absolute error %.12g",maxError);
        end
        % A deterministic full swarm, independent of the optimizer seeds.
        stream=RandStream("mt19937ar","Seed",8675309);
        swarm=studies{d}.config.populationSize;
        batch=(rand(stream,swarm,6)-0.5).*repmat([pi,2*pi],1,3);
        objectives{d}(batch); wait(g);
        tt=tic; objectives{d}(batch); wait(g); gpuSeconds=toc(tt)/swarm;
        fprintf("%s GPU parity max error %.3g; CPU %.4f s/FE; GPU %.4f s/FE; speedup %.2fx\n", ...
            names(d),maxError,cpuSeconds,gpuSeconds,cpuSeconds/gpuSeconds);
        fprintf("Estimated GPU objective time for this DEM: %.2f hours\n",gpuSeconds*options.Runs*options.Budget/3600);
        benchmarks=[benchmarks;table(names(d),cpuSeconds,gpuSeconds,maxError,cpuSeconds/gpuSeconds, ...
            'VariableNames',{'DEM','CpuSecondsPerFE','GpuSecondsPerFE','MaxAbsError','Speedup'})];
    else
        objectives{d}=@(z)optimization.continuousInformationObjective(z,db{d},dem{d});
        fprintf("Estimated serial objective time for this DEM: %.2f hours\n",elapsed*options.Runs*options.Budget/3600);
    end
end
if studies{1}.config.baseSeed~=studies{2}.config.baseSeed || studies{1}.config.populationSize~=studies{2}.config.populationSize
    error("continuous:Protocol","Discrete seeds or swarm sizes differ.");
end
a=db{1}; b=db{2};
[earthA,sunA]=optimization.selectEphemerides(a,a.tracking.times(:));
[earthB,sunB]=optimization.selectEphemerides(b,b.tracking.times(:));
samePrior=isequaln(a.prior.initialCovariances,b.prior.initialCovariances);
sameTargets=isequaln(a.truth.optimizationStateHistories,b.truth.optimizationStateHistories) && ...
    isequaln(a.tracking.times,b.tracking.times) && isequaln(a.tracking.referenceStateHistories,b.tracking.referenceStateHistories) && ...
    isequaln(a.tracking.stateTransitionHistories,b.tracking.stateTransitionHistories) && ...
    isequaln(a.tracking.processNoiseHistories,b.tracking.processNoiseHistories) && ...
    isequaln(earthA,earthB) && isequaln(sunA,sunB);
sameGrid=isequaln(a.candidates.latitudesRad,b.candidates.latitudesRad) && isequaln(a.candidates.longitudesRad,b.candidates.longitudesRad);
sameModel=isequaln(a.config.terrain,b.config.terrain) && isequaln(a.config.visibility,b.config.visibility) && ...
    isequaln(a.config.moon,b.config.moon) && isequaln(a.estimation,b.estimation) && ...
    isequaln(a.measurement.covariance,b.measurement.covariance);
provenance=table(["Prior";"Targets";"Grid";"Model"],[samePrior;sameTargets;sameGrid;sameModel], ...
    'VariableNames',{'Check','Identical'});
writetable(provenance,fullfile(out,"provenance.csv")); disp(provenance);
if ~all(provenance.Identical), error("continuous:Provenance","Controlled comparison requires identical prior covariance, targets, grid and model."); end
fprintf("Native initial covariances identical: %d; common full-LOLA covariance applied.\n",nativePriorSame);
writetable(priorEffects,fullfile(out,"native_to_common_prior_scores.csv")); disp(priorEffects);
report=struct("provenance",provenance,"benchmark",benchmarks,"priorEffects",priorEffects, ...
    "priorSource",priorSource,"nativePriorSame",nativePriorSame);
if ~isempty(benchmarks), writetable(benchmarks,fullfile(out,"continuous_gpu_benchmark.csv")); end
% Build the corrected synthetic discrete objective only if a rerun is needed.
if ~nativePriorSame || options.Budget~=studies{2}.config.functionEvaluationBudget
    if options.Backend=="gpu"
        discreteObjective=createBatchedInformationObjective(syntheticView,"gpu",options.BatchSize,3);
    else
        discreteObjective=@(ids)optimization.networkObjective(ids,syntheticView,"information");
    end
    probe=discrete{2}{1}.ids(:).';
    expected=optimization.networkObjective(probe,syntheticView,"information");
    observed=discreteObjective(probe);
    if abs(expected-observed)>1e-8*max(1,abs(expected))
        error("continuous:DiscreteGPUParity","Common-prior discrete CPU/GPU mismatch.");
    end
    fprintf("Common-prior synthetic discrete CPU/GPU parity error %.3g\n",abs(expected-observed));
else
    discreteObjective=[];
end
if options.PreflightOnly, return; end
if ~isempty(discreteObjective)
    target=fullfile(out,"Synthetic_discrete_common_prior"); if ~isfolder(target), mkdir(target); end
    manifest=fullfile(folders(2),cases{2}.name,"domain_manifest.mat"); m=dir(manifest);
    signature=struct("budget",options.Budget,"swarm",studies{2}.config.populationSize, ...
        "manifest",manifest,"manifestBytes",m.bytes,"manifestDate",m.datenum, ...
        "prior",priorSource,"backend",options.Backend,"batchSize",options.BatchSize, ...
        "implementation","discrete_common_prior_v1");
    for j=1:options.Runs
        seed=studies{2}.config.baseSeed+j-1;
        file=fullfile(target,sprintf("seed_%d.mat",seed));
        if isfile(file)
            saved=load(file,"record","signature");
            if ~isequaln(saved.signature,signature) || saved.record.rawFE~=options.Budget || saved.record.seed~=seed
                error("continuous:Resume","Incompatible common-prior discrete checkpoint %s.",file);
            end
            record=saved.record;
        else
            fprintf("Synthetic discrete common-LOLA-prior PSO seed %d\n",seed);
            record=searchDiscrete(syntheticView,discreteObjective,seed,options.Budget,signature.swarm,options.Backend);
            tmp=file+".tmp.mat"; save(tmp,"record","signature"); movefile(tmp,file,"f");
        end
        discrete{2}{j}=record;
    end
end
clear discreteObjective syntheticView
% Matched-coordinate terrain profiles at the full-LOLA discrete PSO winner.
exportProfiles(cases{1}.masterCandidateIds,db,dem,out);
if options.Budget~=studies{1}.config.functionEvaluationBudget || options.Budget~=studies{2}.config.functionEvaluationBudget
    warning("continuous:Smoke","Short budget: smoke checkpoints only; no production comparison exported.");
end
continuous={cell(1,options.Runs),cell(1,options.Runs)};
for d=1:2
    target=fullfile(out,names(d)); if ~isfolder(target), mkdir(target); end
    sf=dir(demFiles(d)); mf=dir(studies{d}.config.masterDatabaseFile);
    signature=struct("budget",options.Budget,"swarm",studies{d}.config.populationSize, ...
        "demPath",demFiles(d),"demBytes",sf.bytes,"demDate",sf.datenum, ...
        "dbPath",studies{d}.config.masterDatabaseFile,"dbBytes",mf.bytes,"dbDate",mf.datenum, ...
        "backend",options.Backend,"batchSize",options.BatchSize,"prior",priorSource, ...
        "implementation","continuous_common_prior_v1");
    for j=1:options.Runs
        seed=studies{d}.config.baseSeed+j-1;
        file=fullfile(target,sprintf("seed_%d.mat",seed));
        if isfile(file)
            a=load(file,"record","signature");
            if ~isequaln(a.signature,signature) || a.record.rawFE~=options.Budget || a.record.seed~=seed
                error("continuous:Resume","Incompatible checkpoint %s; choose a new output directory.",file);
            end
            record=a.record;
        else
            fprintf("%s continuous PSO seed %d\n",names(d),seed);
            record=search(db{d},objectives{d},seed,options.Budget,signature.swarm,options.Backend);
            tmp=file+".tmp.mat"; save(tmp,"record","signature"); movefile(tmp,file,"f");
        end
        continuous{d}{j}=record;
    end
end
report.continuous=continuous; report.discrete=discrete;
save(fullfile(out,"continuous_study.mat"),"report","-v7.3");
if options.Budget==studies{1}.config.functionEvaluationBudget && options.Budget==studies{2}.config.functionEvaluationBudget
    exportComparison(continuous,discrete,db,dem,names,out,options.Budget);
end
end

function record=searchDiscrete(database,objective,seed,budget,swarm,backend)
rng(seed,"twister");
problem=struct("nvars",3,"lb",ones(1,3),"ub",database.meta.numberOfCandidates*ones(1,3), ...
    "infeasiblePenalty",database.objective.infeasiblePenalty);
config=struct("optimizer","PSO","functionEvaluationBudget",budget,"populationSize",swarm, ...
    "useVectorizedObjective",backend=="gpu","useParallel",false,"display","iter");
tt=tic; result=optimization.runOptimizer(objective,problem,config); elapsed=toc(tt);
ids=sort(round(result.x(:)));
J=optimization.networkObjective(ids,database,"information");
if result.solverFunctionEvaluations~=budget || abs(J-result.fval)>1e-8*max(1,abs(J))
    error("continuous:DiscreteSearch","Incomplete common-prior discrete run or winner parity failure.");
end
xy=[database.candidates.latitudesRad(ids),database.candidates.longitudesRad(ids)];
record=struct("seed",seed,"ids",ids,"xy",xy,"objective",J,"rawFE",result.solverFunctionEvaluations, ...
    "runtimeSeconds",elapsed,"history",result.history);
end

function record=search(database,objective,seed,budget,swarm,backend)
rng(seed,"twister"); fe=[]; bestJ=[];
opt=optimoptions("particleswarm","SwarmSize",swarm,"MaxIterations",budget/swarm-1, ...
    "MaxStallIterations",max(200,budget/swarm+1),"FunctionTolerance",0,"Display","iter","OutputFcn",@callback, ...
    "UseVectorized",backend=="gpu","UseParallel",false);
t=tic;
[x,J,~,output]=particleswarm(objective, ...
    6,repmat([-pi/2,-pi],1,3),repmat([pi/2,pi],1,3),opt);
elapsed=toc(t);
if output.funccount~=budget || ~isfinite(J) || J>=database.objective.infeasiblePenalty
    error("continuous:Search","Invalid or incomplete PSO run.");
end
record=struct("seed",seed,"xy",reshape(x,2,[]).',"objective",J,"rawFE",output.funccount, ...
    "runtimeSeconds",elapsed,"history",struct("fe",fe,"bestJ",bestJ));
    function stop=callback(v,~)
        stop=false;
        if isempty(fe) || v.funccount>fe(end)
            fe(end+1,1)=v.funccount; bestJ(end+1,1)=v.bestfval;
        end
    end
end

function exportComparison(continuous,discrete,db,dem,names,out,budget)
summary=table(); locations=table(); curves=table(); runs=table();
f=unique(round(linspace(1,budget,min(budget,501)))).';
fig=figure("Visible","off","Color","w"); hold on; grid on;
map=figure("Visible","off","Color","w"); layout=tiledlayout(map,2,2);
for d=1:2
    for c=1:2
        if c==1, rr=discrete{d}; form="Discrete"; else, rr=continuous{d}; form="Continuous"; end
        label=names(d)+" "+form;
        objs=cellfun(@(r)r.objective,rr); times=cellfun(@(r)r.runtimeSeconds,rr);
        [J,k]=min(objs); xy=rr{k}.xy;
        common=optimization.continuousInformationObjective(reshape(xy.',1,[]),db{1},dem{1});
        summary=[summary;table(names(d),form,J,common,median(objs),median(times),numel(rr), ...
            'VariableNames',{'DEM','Formulation','BestJ','LolaEvaluatedJ','MedianJ','MedianRuntimeS','Runs'})];
        locations=[locations;table(repmat(names(d),3,1),repmat(form,3,1),(1:3).',rad2deg(xy(:,1)), ...
            mod(rad2deg(xy(:,2))+180,360)-180,'VariableNames',{'DEM','Formulation','Sensor','LatitudeDeg','LongitudeDeg'})];
        vals=nan(numel(f),numel(rr));
        ax=nexttile(layout); hold(ax,"on");
        for j=1:numel(rr)
            r=rr{j}; [ff,ix]=unique(r.history.fe(:),"last"); hh=r.history.bestJ(:); hh=hh(ix);
            vals(:,j)=interp1(ff,hh,min(f,ff(end)),"previous",NaN);
            runs=[runs;table(names(d),form,r.seed,r.objective,r.rawFE,r.runtimeSeconds, ...
                'VariableNames',{'DEM','Formulation','Seed','Objective','FE','RuntimeS'})];
            scatter(ax,mod(rad2deg(r.xy(:,2))+180,360)-180,rad2deg(r.xy(:,1)),8,[.65 .65 .65],"filled");
        end
        scatter(ax,mod(rad2deg(xy(:,2))+180,360)-180,rad2deg(xy(:,1)),40,"r","filled");
        xlim(ax,[-180 180]); ylim(ax,[-90 90]); grid(ax,"on"); xlabel(ax,"Longitude (deg)"); ylabel(ax,"Latitude (deg)"); title(ax,label);
        q=prctile(vals,[25 50 75],2);
        curves=[curves;table(repmat(names(d),numel(f),1),repmat(form,numel(f),1),f,q(:,1),q(:,2),q(:,3), ...
            'VariableNames',{'DEM','Formulation','FE','Q25','Median','Q75'})];
        figure(fig); plot(f,q(:,2),"DisplayName",label,"LineWidth",1.4);
    end
end
figure(fig); xlabel("Function evaluations"); ylabel("Negative information gain"); legend("Location","best");
exportgraphics(fig,fullfile(out,"continuous_discrete_convergence.pdf"),"ContentType","vector");
exportgraphics(map,fullfile(out,"continuous_discrete_locations.pdf"),"ContentType","vector"); close(fig); close(map);
writetable(summary,fullfile(out,"continuous_discrete_performance.csv"));
writetable(locations,fullfile(out,"continuous_discrete_locations.csv"));
writetable(curves,fullfile(out,"continuous_discrete_convergence.csv"));
writetable(runs,fullfile(out,"continuous_discrete_runs.csv"));
end

function exportProfiles(ids,db,dem,out)
xy=[db{1}.candidates.latitudesRad(ids(:)),db{1}.candidates.longitudesRad(ids(:))];
z=reshape(xy.',1,[]);
[~,e1,h1,az]=optimization.continuousInformationObjective(z,db{1},dem{1});
[~,e2,h2,az2]=optimization.continuousInformationObjective(z,db{1},dem{2});
if ~isequal(az,az2), error("continuous:Profiles","Azimuth grids differ."); end
fig=figure("Visible","off","Color","w"); layout=tiledlayout(fig,2,2);
ax=nexttile(layout); bar(ax,[e1(:),e2(:)]); xlabel(ax,"Observer"); ylabel(ax,"Terrain elevation (km)"); legend(ax,["LOLA","Synthetic"],"Location","best");
for j=1:numel(ids)
    ax=nexttile(layout); plot(ax,rad2deg(az),rad2deg(h1(j,:)),"-",rad2deg(az),rad2deg(h2(j,:)),"--");
    title(ax,sprintf("Observer %d (%.2f, %.2f deg)",j,rad2deg(xy(j,1)),mod(rad2deg(xy(j,2))+180,360)-180));
    xlabel(ax,"Azimuth (deg)"); ylabel(ax,"Horizon (deg)"); grid(ax,"on");
end
exportgraphics(fig,fullfile(out,"dem_profile_comparison.pdf"),"ContentType","vector"); close(fig);
writetable(table((1:numel(ids)).',rad2deg(xy(:,1)),rad2deg(xy(:,2)),e1(:),e2(:), ...
    sqrt(mean(rad2deg(h1-h2).^2,2)), ...
    'VariableNames',{'Observer','LatitudeDeg','LongitudeDeg','LolaElevationKm','SyntheticElevationKm','HorizonRmseDeg'}), ...
    fullfile(out,"dem_profile_comparison.csv"));
end
