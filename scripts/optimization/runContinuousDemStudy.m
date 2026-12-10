function report=runContinuousDemStudy(options)
% Paired global three-sensor PSO: 50 runs x 18000 FE per DEM by default.
% Uses the completed discrete PSO campaigns, with no rebuilding or overwriting.
arguments
    options.FullStudy (1,1) string = "results/paper_study_full_resolution"
    options.SyntheticStudy (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.FullDem (1,1) string = "data/Full_Resolution_DEM.mat"
    options.SyntheticDem (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    options.OutputDirectory (1,1) string = "results/continuous_dem_comparison"
    options.Runs (1,1) double {mustBeInteger,mustBePositive} = 50
    options.Budget (1,1) double {mustBeInteger,mustBePositive} = 18000
    options.PreflightOnly (1,1) logical = false
end
folders=[options.FullStudy options.SyntheticStudy]; demFiles=[options.FullDem options.SyntheticDem];
names=["LOLA","Synthetic"]; out=options.OutputDirectory;
if ~isfolder(out), mkdir(out); end
db=cell(1,2); dem=cell(1,2); cases=cell(1,2); studies=cell(1,2);
discrete={cell(1,options.Runs),cell(1,options.Runs)};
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
    fprintf("Estimated serial objective time for this DEM: %.2f hours\n",elapsed*options.Runs*options.Budget/3600);
end
if studies{1}.config.baseSeed~=studies{2}.config.baseSeed || studies{1}.config.populationSize~=studies{2}.config.populationSize
    error("continuous:Protocol","Discrete seeds or swarm sizes differ.");
end
a=db{1}; b=db{2};
samePrior=isequaln(a.prior,b.prior);
sameTargets=isequaln(a.truth.optimizationStateHistories,b.truth.optimizationStateHistories) && ...
    isequaln(a.tracking.times,b.tracking.times) && isequaln(a.tracking.referenceStateHistories,b.tracking.referenceStateHistories);
sameGrid=isequaln(a.candidates.latitudesRad,b.candidates.latitudesRad) && isequaln(a.candidates.longitudesRad,b.candidates.longitudesRad);
sameModel=isequaln(a.config.terrain,b.config.terrain) && isequaln(a.config.visibility,b.config.visibility) && ...
    isequaln(a.config.moon,b.config.moon) && isequaln(a.estimation,b.estimation) && ...
    isequaln(a.measurement.covariance,b.measurement.covariance);
provenance=table(["Prior";"Targets";"Grid";"Model"],[samePrior;sameTargets;sameGrid;sameModel], ...
    'VariableNames',{'Check','Identical'});
writetable(provenance,fullfile(out,"provenance.csv")); disp(provenance);
if ~all(provenance.Identical), warning("continuous:Provenance","Terrain-only attribution is confounded by differing baseline inputs; native runs use their own matched baseline."); end
report=struct("provenance",provenance);
if options.PreflightOnly, return; end
% Matched-coordinate terrain profiles at the full-LOLA discrete PSO winner.
exportProfiles(cases{1}.masterCandidateIds,db,dem,out);
if options.Budget~=studies{1}.config.functionEvaluationBudget || options.Budget~=studies{2}.config.functionEvaluationBudget
    warning("continuous:Smoke","Short budget: continuous checkpoints only; no production comparison exported.");
end
continuous={cell(1,options.Runs),cell(1,options.Runs)};
for d=1:2
    target=fullfile(out,names(d)); if ~isfolder(target), mkdir(target); end
    sf=dir(demFiles(d)); mf=dir(studies{d}.config.masterDatabaseFile);
    signature=struct("budget",options.Budget,"swarm",studies{d}.config.populationSize, ...
        "demPath",demFiles(d),"demBytes",sf.bytes,"demDate",sf.datenum, ...
        "dbPath",studies{d}.config.masterDatabaseFile,"dbBytes",mf.bytes,"dbDate",mf.datenum);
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
            record=search(db{d},dem{d},seed,options.Budget,signature.swarm);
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

function record=search(database,dem,seed,budget,swarm)
rng(seed,"twister"); fe=[]; bestJ=[];
opt=optimoptions("particleswarm","SwarmSize",swarm,"MaxIterations",budget/swarm-1, ...
    "MaxStallIterations",max(200,budget/swarm+1),"FunctionTolerance",0,"Display","iter","OutputFcn",@callback);
t=tic;
[x,J,~,output]=particleswarm(@(z)optimization.continuousInformationObjective(z,database,dem), ...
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
