function tests = testRevisedStudy
tests=functiontests(localfunctions);
end
function setupOnce(~)
root=fileparts(fileparts(fileparts(mfilename("fullpath")))); addpath(root); setupProject;
addpath(fullfile(root,"tests","fixtures"));
end
function testOverlappingCirclesUseMatching(testCase)
[ok,assignment]=optimization.canAssignDistinctAnchors(logical([1 1 0;1 0 0;0 1 1]));
verifyTrue(testCase,ok); verifyEqual(testCase,assignment,[2;1;3]);
verifyFalse(testCase,optimization.canAssignDistinctAnchors(logical([1 0;1 0])));
end
function testOneCandidateSetAndGeodesicMasks(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,~]=createRevisedStudyFixture(folder);
[views,report]=derivePaperDomains(db);
verifyEqual(testCase,numel(views.global.meta.sharedSourceCandidateIds),db.meta.numberOfCandidates);
verifyTrue(testCase,all(ismember(views.clps_fixed.meta.sharedSourceCandidateIds,views.clps.meta.sharedSourceCandidateIds)));
verifyEqual(testCase,views.global.visibility.candidateChunks.filePath,views.clps.visibility.candidateChunks.filePath);
for k=1:height(report.activeSites)
    ids=views.clps.config.domainComparison.anchorMembership(:,k);
    lat=views.clps.candidates.latitudesRad(ids); lon=views.clps.candidates.longitudesRad(ids);
    lat0=deg2rad(report.activeSites.LatitudeDeg(k)); lon0=deg2rad(report.activeSites.LongitudeDeg(k));
    a=sin((lat-lat0)/2).^2+cos(lat).*cos(lat0).*sin((lon-lon0)/2).^2;
    verifyLessThanOrEqual(testCase,2*1737.4*asin(sqrt(a)),100+1e-8);
end
% An anchor-free global candidate survives even with zero visibility.
verifyFalse(testCase,views.global.config.domainComparison.enforceSiteGroups);
end
function testPolarChoiceUsesIdenticalVisibilityGates(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,~]=createRevisedStudyFixture(folder);
saved=load(db.visibility.candidateChunks.filePath,"filteredAvailability");
filteredAvailability=false(size(saved.filteredAvailability));
id=find(abs(db.candidates.latitudesRad-deg2rad(-75))<1e-12 & ...
    abs(db.candidates.longitudesRad-deg2rad(132))<1e-12);
filteredAvailability(id,:,:)=true;
save(db.visibility.candidateChunks.filePath,"filteredAvailability","-v7.3");
[~,report]=derivePaperDomains(db);
verifyEqual(testCase,report.selectedSiteId,"POLE_SCHRODINGER");
verifyEqual(testCase,report.comparison.AcceptedSensorObjectEpochs,[0;6]);
end
function testCompleteThreeDomainWorkflow(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,file]=createRevisedStudyFixture(folder);
config=paperStudyConfiguration(file,fullfile(folder,"study"));
config.optimizer="ABC"; config.objectiveBackend="cpu";
config.populationSize=8; config.functionEvaluationBudget=24;
config.numberOfRuns=1; config.globalNetworkSizes=[3 5]; config.monteCarloSamples=12;
config.makePlots=true;
before=rng;
study=runRevisedPaperStudy(config);
verifyEqual(testCase,study.status,"complete");
verifyEqual(testCase,numel(study.cases),4);
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"study_summary.csv")));
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"global_monte_carlo_comparison.png")));
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"global_monte_carlo_comparison.pdf")));
locations=plotPaperStudyLocations(config.outputDirectory);
verifyEqual(testCase,locations.Runs,[0;1;1;1]);
verifyEqual(testCase,locations.LocationCount,[0;3;3;5]);
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"paper_case_polar_locations.png")));
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"paper_case_polar_locations.pdf")));
first=load(fullfile(study.cases{1}.folder,"global_benchmark.mat"));
second=load(fullfile(study.cases{2}.folder,"global_benchmark.mat"));
verifyEqual(testCase,first.benchmark.masterCandidateIds,second.benchmark.masterCandidateIds);
verifyEqual(testCase,first.benchmark.objectives,second.benchmark.objectives);
[views,report]=derivePaperDomains(db);
savedDomain=load(fullfile(study.cases{2}.folder,"domain_manifest.mat"),"database");
clps=savedDomain.database;
selected=views.clps_fixed.meta.sharedSourceCandidateIds(study.fixedSelection.selectionOrder);
[~,columns]=ismember(selected,report.anchorMasterIds);
expectedMembership=views.global.config.domainComparison.anchorMembership(:,columns);
verifyEqual(testCase,clps.meta.sharedSourceCandidateIds,find(any(expectedMembership,2)));
verifyEqual(testCase,clps.config.domainComparison.anchorMembership,expectedMembership(any(expectedMembership,2),:));
verifyEqual(testCase,study.neighborhoodAnchors.MasterCandidateId,selected);
verifyEqual(testCase,study.sequentialStages.Objective,study.fixedSelection.stageObjectives);
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"sequential_stages.csv")));
verifyTrue(testCase,isfile(fullfile(config.outputDirectory,"clps_neighborhood_anchors.csv")));
verifyLessThan(testCase,clps.meta.numberOfCandidates,views.clps.meta.numberOfCandidates);
for k=1:numel(study.cases)
    current=study.cases{k}; ids=current.masterCandidateIds;
    verifyEqual(testCase,current.objective,optimization.networkObjective(ids,views.global,"information"),'AbsTol',1e-12);
    saved=load(fullfile(current.folder,"ekf_validation.mat"));
    verifyTrue(testCase,all(isfinite(saved.validation.covarianceHistories),"all"));
    verifyTrue(testCase,all(isfinite(saved.validation.rmsPositionErrorKm)));
end
last=study.cases{end};
checkpoint=fullfile(last.folder,"seed_1000","checkpoint.mat");
checkpointBefore=dir(checkpoint);
study.cases(end)=[]; study.status="failed";
save(fullfile(config.outputDirectory,"study.mat"),"study","-v7.3");
resumed=runRevisedPaperStudy(config);
verifyEqual(testCase,resumed.status,"complete");
verifyEqual(testCase,resumed.cases{end}.masterCandidateIds,last.masterCandidateIds);
after=dir(checkpoint);
verifyEqual(testCase,after.datenum,checkpointBefore.datenum);
changed=config; changed.baseSeed=config.baseSeed+1;
verifyError(testCase,@()runRevisedPaperStudy(changed),'runRevisedPaperStudy:ResumeMismatch');
config.resume=false;
verifyError(testCase,@()runRevisedPaperStudy(config),'runRevisedPaperStudy:OutputExists');
% Audit the actual completed fixture twice, then deliberately corrupt a
% saved run summary and check that the read-only verifier rejects it.
report=verifyFullResolutionStudy(config.outputDirectory,config.outputDirectory, ...
    ExpectedDemFile=db.meta.demSource,RequireProductionPlan=false,MakePlots=false);
verifyEqual(testCase,height(report.audit),8);
verifyEqual(testCase,height(report.pairedRuns),3);
verifyTrue(testCase,all(report.audit.Passed));
verifyEqual(testCase,report.comparison.DeltaObjective,zeros(4,1),'AbsTol',1e-12);
verifyEqual(testCase,report.comparison.SharedCandidateCount,report.comparison.NetworkSize);
verifyTrue(testCase,all(report.provenance.Identical));
verifyTrue(testCase,isfile(report.workbook));
plots=plotFullResolutionStudy(config.outputDirectory,config.outputDirectory,MakePlots=false);
for k=2:height(plots.plan)
    curve=plots.curves{k,1};
    verifyEqual(testCase,curve,plots.curves{k,2});
    verifyEqual(testCase,curve.Median(end),resumed.cases{k}.objective,'AbsTol',1e-12);
    verifyEqual(testCase,size(plots.locations{k,1},1),plots.plan.NetworkSize(k));
    verifyEqual(testCase,sortrows(plots.locations{k,1}),sortrows(plots.selected{k,1}),'AbsTol',1e-10);
end
runFile=fullfile(last.folder,"independent_runs.csv"); originalRuns=readtable(runFile);
broken=originalRuns; broken.objective(1)=broken.objective(1)+1; writetable(broken,runFile);
verifyError(testCase,@()verifyFullResolutionStudy(config.outputDirectory,config.outputDirectory, ...
    ExpectedDemFile=db.meta.demSource,RequireProductionPlan=false,MakePlots=false),"fullStudy:History");
writetable(originalRuns,runFile);
afterAudit=dir(checkpoint); verifyEqual(testCase,afterAudit.datenum,checkpointBefore.datenum);
rng(before);
end
function testProductionCasePlan(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[~,file]=createRevisedStudyFixture(folder,[600;1200;1800],500);
config=paperStudyConfiguration(file,fullfile(folder,"study"));
config.objectiveBackend="cpu"; config.validateOnly=true;
study=runRevisedPaperStudy(config);
verifyEqual(testCase,study.plannedRuns,1050);
verifyEqual(testCase,height(study.casePlan),22);
verifyEqual(testCase,study.casePlan.Optimizer(1),"SEQUENTIAL");
verifyEqual(testCase,study.casePlan.Optimizer(2:4),["GA";"PSO";"ABC"]);
verifyEqual(testCase,study.casePlan.Domain(2:4),repmat("clps",3,1));
verifyEqual(testCase,study.casePlan.NetworkSize(5:22),repelem([3;5;7;10;25;100],3));
verifyEqual(testCase,study.casePlan.Optimizer(5:22),repmat(["GA";"PSO";"ABC"],6,1));
verifyFalse(testCase,isfolder(config.outputDirectory));
end
function testFullRevisionDemProvenanceAndCaseMatrix(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[database,originalFile]=createRevisedStudyFixture(folder,[600;1200;1800],500);
revisedDem=fullfile(folder,"Synthetic_Lunar_DEM_Revised.mat");
DEM=griddedInterpolant({linspace(-pi/2,pi/2,25).',linspace(0,2*pi,49).'}, ...
    0.125*ones(25,49),"linear","none");
save(revisedDem,"DEM");
out=fullfile(folder,"full_revised_study");
verifyError(testCase,@()paperStudyConfiguration(originalFile,out,revisedDem),"paperStudy:DemMismatch");
% The new database records globally changed elevations rather than merely
% renaming the original DEM. Check the on-demand Jacobians at a non-CLPS site.
original=database;
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(revisedDem);
database.candidates.sensorElevationsKm=dem(database.candidates.latitudesRad(:),database.candidates.longitudesRad(:));
database.meta.demSource=revisedDem; database.config.demSource=revisedDem;
revisedFile=fullfile(folder,"full_revised_master.mat");
database.config.outputFile=revisedFile;
save(revisedFile,"database","-v7.3");
[views,~]=derivePaperDomains(original);
outside=find(~any(views.global.config.domainComparison.anchorMembership,2),1);
verifyNotEmpty(testCase,outside);
verifyEqual(testCase,database.candidates.sensorElevationsKm(outside),0.125,'AbsTol',1e-12);
delta=optimization.computeSelectedJacobians(database,outside)-optimization.computeSelectedJacobians(original,outside);
verifyGreaterThan(testCase,norm(delta(:)),0);
config=paperStudyConfiguration(revisedFile,out,revisedDem);
config.objectiveBackend="cpu"; config.validateOnly=true;
study=runRevisedPaperStudy(config);
verifyEqual(testCase,study.status,"validated");
verifyEqual(testCase,study.plannedRuns,1050);
verifyEqual(testCase,height(study.casePlan),22);
verifyEqual(testCase,study.casePlan.Domain,["clps_fixed";repmat("clps",3,1);repmat("global",18,1)]);
verifyEqual(testCase,study.casePlan.Optimizer,["SEQUENTIAL";repmat(["GA";"PSO";"ABC"],7,1)]);
verifyEqual(testCase,study.casePlan.NetworkSize,[3;repelem([3;3;5;7;10;25;100],3)]);
verifyEqual(testCase,study.config.ekf.demFile,string(java.io.File(char(revisedDem)).getCanonicalPath()));
verifyFalse(testCase,isfolder(out));
end
function testClpsOnlyRevisedDemPlan(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,file]=createRevisedStudyFixture(folder);
% Mimic the revised input filename and deliberately pin the other polar proxy.
demFile=fullfile(folder,"Synthetic_Lunar_DEM_CLPS_Revised.mat");
copyfile(db.meta.demSource,demFile);
db.meta.demSource=demFile;
database=db; save(file,"database","-v7.3");
[~,report]=derivePaperDomains(db);
sites=db.config.domainComparison.sites;
other=sites.SiteId(sites.Role=="south_pole_option" & sites.SiteId~=report.selectedSiteId);
near=sites.SiteId(sites.Role=="anchor" & abs(mod(sites.LongitudeDeg+180,360)-180)<=90);
far=sites.SiteId(sites.Role=="anchor" & abs(mod(sites.LongitudeDeg+180,360)-180)>90);
if other=="POLE_SCHRODINGER"
    pinned=[near(1);other;near(2)];
else
    pinned=[near(1);far(1);other];
end
config=paperStudyConfiguration(file,fullfile(folder,"revised"));
config.globalNetworkSizes=[]; config.optimizers=["GA","PSO","ABC"];
config.neighborhoodSiteIds=pinned; config.clpsRevisedOnly=true;
config.objectiveBackend="cpu"; config.validateOnly=true;
study=runRevisedPaperStudy(config);
verifyEqual(testCase,study.plannedRuns,150);
verifyEqual(testCase,study.casePlan.Domain,repmat("clps",3,1));
verifyEqual(testCase,study.casePlan.Optimizer,["GA";"PSO";"ABC"]);
bad=config; bad.optimizers=["ABC","SURROGATE"];
verifyError(testCase,@()runRevisedPaperStudy(bad),"runRevisedPaperStudy:RevisedOptimizers");
verifyTrue(testCase,isempty(study.sequentialStages));
verifyEqual(testCase,sort(study.neighborhoodAnchors.SiteId),sort(pinned));
verifyEqual(testCase,study.config.ekf.demFile,string(demFile));
verifyFalse(testCase,isfolder(config.outputDirectory));
end
function testRevisedClpsWritesOnlyNamespacedNeighborhoodResults(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[~,file]=createRevisedStudyFixture(folder);
out=fullfile(folder,"original_study"); mkdir(out);
study=struct("status","original"); save(fullfile(out,"study.mat"),"study");
writelines("original summary",fullfile(out,"study_summary.csv"));
writelines("original anchors",fullfile(out,"clps_neighborhood_anchors.csv"));
originalSummary=fileread(fullfile(out,"study_summary.csv"));
originalAnchors=fileread(fullfile(out,"clps_neighborhood_anchors.csv"));
mkdir(fullfile(out,"clps_n3_abc")); mkdir(fullfile(out,"clps_fixed_n3")); mkdir(fullfile(out,"global_n3_abc"));
listing=dir(out); before=sort(string({listing.name}));
config=paperStudyConfiguration(file,out);
config.globalNetworkSizes=[]; config.clpsRevisedOnly=true;
config.neighborhoodSiteIds=["BGM1";"BGM2";"IM3"];
config.optimizer="ABC"; config.objectiveBackend="cpu";
config.populationSize=8; config.functionEvaluationBudget=24;
config.numberOfRuns=1; config.monteCarloSamples=12; config.makePlots=true;
revised=runRevisedPaperStudy(config);
verifyEqual(testCase,revised.status,"complete");
verifyEqual(testCase,numel(revised.cases),1);
verifyEqual(testCase,revised.cases{1}.name,"clps_revised_n3_abc");
verifyTrue(testCase,isempty(revised.sequentialStages));
original=load(fullfile(out,"study.mat"),"study");
verifyEqual(testCase,original.study,study);
verifyEqual(testCase,fileread(fullfile(out,"study_summary.csv")),originalSummary);
verifyEqual(testCase,fileread(fullfile(out,"clps_neighborhood_anchors.csv")),originalAnchors);
listing=dir(out); actual=setdiff(string({listing.name}),before);
expected=["clps_revised_n3_abc","clps_revised_study.mat","clps_revised_case_plan.csv", ...
    "clps_revised_neighborhood_anchors.csv","clps_revised_study_summary.csv", ...
    "clps_revised_global_monte_carlo_comparison.png","clps_revised_global_monte_carlo_comparison.pdf"];
verifyEqual(testCase,sort(actual),sort(expected));
resumed=runRevisedPaperStudy(config);
verifyEqual(testCase,resumed.cases{1}.masterCandidateIds,revised.cases{1}.masterCandidateIds);
locations=plotPaperStudyLocations(out,"",true);
verifyEqual(testCase,locations.Runs,1);
verifyTrue(testCase,isfile(fullfile(out,"clps_revised_paper_case_polar_locations.png")));
verifyFalse(testCase,isfile(fullfile(out,"paper_case_polar_locations.png")));
% Simulate a legacy campaign interrupted at SURROGATE. Its scientific
% identity is unchanged, but its optimizer list and two source stamps differ.
study=resumed; study.status="running";
study.config.optimizers=["ABC","SURROGATE"];
study.identity.config.optimizers=study.config.optimizers;
study.casePlan=[study.casePlan;table("clps",3,"SURROGATE", ...
    'VariableNames',study.casePlan.Properties.VariableNames)];
for j=1:numel(study.identity.files)
    if endsWith(study.identity.files{j}{1},"runRevisedPaperStudy.m")
        study.identity.files{j}{3}=study.identity.files{j}{3}-1;
    end
end
save(fullfile(out,"clps_revised_study.mat"),"study","-v7.3");
surrogate=fullfile(out,"clps_revised_n3_surrogate"); mkdir(surrogate);
seedFile=fullfile(revised.cases{1}.folder,"seed_1000","checkpoint.mat");
beforeSeed=dir(seedFile);
config.finalizeOnly=true;
finished=runRevisedPaperStudy(config);
verifyEqual(testCase,finished.status,"complete");
verifyEqual(testCase,finished.casePlan.Optimizer,"ABC");
verifyEqual(testCase,numel(finished.cases),1);
summary=readtable(fullfile(out,"clps_revised_study_summary.csv"),"TextType","string");
verifyEqual(testCase,summary.optimizer,"ABC");
verifyTrue(testCase,isfolder(surrogate)); % cleanup is explicitly user-controlled
afterSeed=dir(seedFile); verifyEqual(testCase,afterSeed.datenum,beforeSeed.datenum);
% A missing case artifact is rebuilt using the same seed, not reoptimized.
delete(fullfile(finished.cases{1}.folder,"selected_network.csv"));
finished=runRevisedPaperStudy(config);
verifyEqual(testCase,finished.status,"complete");
verifyTrue(testCase,isfile(fullfile(finished.cases{1}.folder,"selected_network.csv")));
afterSeed=dir(seedFile); verifyEqual(testCase,afterSeed.datenum,beforeSeed.datenum);
end
function testRevisedClpsReusesGlobalCandidateIds(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[database,source]=createRevisedStudyFixture(folder);
database.config.terrain.maximumRangeKm=1;
database.config.terrain.rangeStepKm=1;
database.config.terrain.horizonAzimuthStepRad=pi;
database.terrain.horizonAzimuthsRad=[0;pi;2*pi];
n=database.meta.numberOfCandidates;
nt=numel(database.tracking.times);
database.ephemeris.earthPositionsMci=repmat([384400;0;0],1,nt);
database.ephemeris.sunPositionsMci=repmat([0;149597870.7;0],1,nt);
originalChunk=database.visibility.candidateChunks.filePath;
maximumTerrainElevationRad=zeros(n,3);
sensorElevationsKm=zeros(n,1);
save(originalChunk,"maximumTerrainElevationRad","sensorElevationsKm","-append");
database.terrain.candidateChunks=database.visibility.candidateChunks;
save(source,"database","-v7.3");
before=load(originalChunk);
sites=database.config.domainComparison.sites;
anchors=sites(ismember(sites.SiteId,["IM3","BGM1","BGM2"]),:);
DEM=griddedInterpolant({linspace(-pi/2,pi/2,401).',linspace(0,2*pi,801).'}, ...
    0.1*ones(401,801),"linear","none");
demFile=fullfile(folder,"Synthetic_Lunar_DEM_CLPS_Revised.mat"); save(demFile,"DEM");
out=fullfile(folder,"clps_revised","optimization_database.mat");
buildRevisedClpsDatabase(source,demFile,anchors,out,true);
verifyFalse(testCase,isfolder(fileparts(out)));
buildRevisedClpsDatabase(source,demFile,anchors,out);
revised=load(out,"database"); revised=revised.database;
ids=revised.meta.revisedClpsIdentity.affectedIds;
other=setdiff((1:n).',ids);
verifyNotEmpty(testCase,other);
verifyEqual(testCase,revised.candidates.latitudesRad,database.candidates.latitudesRad);
verifyEqual(testCase,revised.candidates.longitudesRad,database.candidates.longitudesRad);
verifyEqual(testCase,revised.candidates.originalIndices,database.candidates.originalIndices);
verifyEqual(testCase,revised.prior,database.prior);
verifyEqual(testCase,revised.tracking.referenceStateHistories,database.tracking.referenceStateHistories);
verifyEqual(testCase,revised.candidates.sensorElevationsKm(ids),0.1*ones(numel(ids),1),'AbsTol',1e-12);
verifyEqual(testCase,revised.candidates.sensorElevationsKm(other),database.candidates.sensorElevationsKm(other));
verifyEqual(testCase,optimization.loadChunkedCandidateData(revised,other,"filteredAvailability"), ...
    before.filteredAvailability(other,:,:));
verifyEqual(testCase,load(originalChunk),before);
verifyEqual(testCase,buildRevisedClpsDatabase(source,demFile,anchors,out), ...
    string(java.io.File(char(out)).getCanonicalPath()));
% A globally revised DEM updates even candidates outside the local footprint.
fullOut=fullfile(folder,"full","optimization_database.mat");
buildRevisedClpsDatabase(source,demFile,anchors,fullOut,false,false,2,true);
full=load(fullOut,"database"); full=full.database;
verifyEqual(testCase,full.meta.revisedClpsIdentity.affectedIds,(1:n).');
verifyEqual(testCase,full.candidates.sensorElevationsKm,0.1*ones(n,1),'AbsTol',1e-12);
verifyEqual(testCase,full.prior,database.prior);
verifyEqual(testCase,load(originalChunk),before);
% When PCT is available, exercise the actual worker implementation and
% verify identical physics and source preservation. The small fixture has
% one affected chunk, so the worker count is capped at one here.
if ~isempty(ver('parallel')) && license('test','Distrib_Computing_Toolbox') && isempty(gcp('nocreate'))
    parallelOut=fullfile(folder,"parallel","optimization_database.mat");
    buildRevisedClpsDatabase(source,demFile,anchors,parallelOut,false,true,2);
    parallel=load(parallelOut,"database"); parallel=parallel.database;
    verifyEqual(testCase,parallel.candidates.sensorElevationsKm,revised.candidates.sensorElevationsKm);
    verifyEqual(testCase,optimization.loadChunkedCandidateData(parallel,(1:n).',"filteredAvailability"), ...
        optimization.loadChunkedCandidateData(revised,(1:n).',"filteredAvailability"));
    verifyEqual(testCase,load(originalChunk),before);
    verifyTrue(testCase,isempty(gcp('nocreate')));
end
end
function testBenchmarkIsReproducibleAndRestoresRng(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,~]=createRevisedStudyFixture(folder); [views,~]=derivePaperDomains(db);
before=rng; a=benchmarkGlobalNetworks(views.global,3,20,17,[1;2;3]);
verifyEqual(testCase,rng,before);
b=benchmarkGlobalNetworks(views.global,3,20,17,[1;2;3]);
verifyEqual(testCase,a.masterCandidateIds,b.masterCandidateIds);
verifyEqual(testCase,a.objectives,b.objectives);
for k=1:20, verifyEqual(testCase,numel(unique(a.masterCandidateIds(k,:))),3); end
verifyEqual(testCase,a.numberRandomStrictlyBetter,nnz(a.objectives<a.selectedObjective));
end
function testEkfNoiseUsesPhysicalIdsAcrossViews(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,~]=createRevisedStudyFixture(folder); [views,~]=derivePaperDomains(db);
ids=(1:3).'; masterIds=views.clps.meta.sharedSourceCandidateIds(ids);
a=optimization.validateNetworkEkf(views.clps,ids);
b=optimization.validateNetworkEkf(views.global,masterIds);
verifyEqual(testCase,a.rightAscension,b.rightAscension);
verifyEqual(testCase,a.declination,b.declination);
verifyEqual(testCase,a.stateHistories,b.stateHistories,'AbsTol',1e-12);
verifyEqual(testCase,a.noisePolicy,"physical_candidate_and_object_stream_v2");
end
function testPlanAndFinalizeCreateReusablePaperManifests(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
options=struct("spacingKm",1800,"planOnly",true,"outputRoot",fullfile(folder,"unbuilt"));
plan=planDomainDatabase("paper_shared",options);
verifyEqual(testCase,plan.domain,"paper_shared");
buildDomainDatabase("paper_shared",options);
verifyFalse(testCase,isfolder(options.outputRoot));
masterFolder=fullfile(folder,"paper_shared"); mkdir(masterFolder);
[db,file]=createRevisedStudyFixture(masterFolder,(600:600:3*86400).');
before=dir(db.visibility.candidateChunks.filePath);
finalizeDomainDatabase(file);
verifyTrue(testCase,isfile(fullfile(folder,"polar_selection.mat")));
for domain=["clps_fixed","clps","global"]
    manifest=fullfile(folder,domain,"optimization_database.mat");
    verifyTrue(testCase,isfile(manifest));
    saved=load(manifest,"database");
    verifyEqual(testCase,saved.database.meta.sharedSourceFile,file);
    verifyEqual(testCase,saved.database.visibility.candidateChunks.filePath,db.visibility.candidateChunks.filePath);
end
finalizeDomainDatabase(file); % Idempotent view recovery; physical chunks untouched.
verifyEqual(testCase,dir(db.visibility.candidateChunks.filePath),before);
end
