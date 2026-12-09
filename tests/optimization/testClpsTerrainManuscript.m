function tests=testClpsTerrainManuscript
% Exercise the manuscript workflow with real paired searches and a terrain update.
tests=functiontests(localfunctions);
end

function setupOnce(~)
root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
addpath(root); setupProject; addpath(fullfile(root,"tests","fixtures"));
end

function testPairedCampaignExportsAndNumericalAccounting(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[database,source]=createRevisedStudyFixture(folder);
% Populate the terrain and ephemeris fields used by real screening.
database.config.terrain.maximumRangeKm=1;
database.config.terrain.rangeStepKm=1;
database.config.terrain.horizonAzimuthStepRad=pi;
c=database.config;
times=database.tracking.times(:); no=database.meta.numberOfObjects;
earth=repmat([384400;0;0],1,numel(times));
sun=repmat([0;149597870.7;0],1,numel(times));
database.ephemeris=struct("earthPositionsMci",earth,"sunPositionsMci",sun);
lat=linspace(-pi/2,pi/2,401).'; lon=linspace(0,2*pi,801).';
DEM=griddedInterpolant({lat,lon},zeros(numel(lat),numel(lon)),"linear","none");
save(database.meta.demSource,"DEM");
[az,maximumTerrainElevationRad,~,sensorElevationsKm]=digitalElevationModel.buildMaximumTerrainHorizonDatabase( ...
    database.candidates.latitudesRad,database.candidates.longitudesRad,DEM,1,1,pi,c.moon.radiusKm);
database.terrain.horizonAzimuthsRad=az;
database.terrain.candidateChunks=database.visibility.candidateChunks;
filteredAvailability=optimization.buildFilteredVisibilityMasks(times,database.tracking.referenceStateHistories, ...
    database.candidates.latitudesRad,database.candidates.longitudesRad,DEM,az,maximumTerrainElevationRad, ...
    earth,sun,c.visibility.minimumElevationRad,c.terrain.horizonMarginRad,c.visibility.earthRadiusKm, ...
    c.visibility.sunRadiusKm,c.visibility.sunMinimumAngularSeparationRad,c.moon.radiusKm,c.moon.theta0Rad, ...
    2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
save(database.visibility.candidateChunks.filePath,"filteredAvailability","maximumTerrainElevationRad","sensorElevationsKm","-append");
save(source,"database","-v7.3");
% Actually change one region while preserving native sampling and frozen tracking.
sites=database.config.domainComparison.sites;
anchors=sites(ismember(sites.SiteId,["BGM1","BGM2","IM3"]),:);
site=anchors(anchors.SiteId=="BGM1",:);
values=zeros(numel(lat),numel(lon));
values(abs(lat-deg2rad(site.LatitudeDeg))<deg2rad(3), ...
    abs(lon-deg2rad(site.LongitudeDeg))<deg2rad(3))=.125;
DEM.Values=values;
newDem=fullfile(folder,"revised.mat"); save(newDem,"DEM");
revisedFile=fullfile(folder,"revision","optimization_database.mat");
buildRevisedClpsDatabase(source,newDem,anchors,revisedFile);
out=fullfile(folder,"study");
config=paperStudyConfiguration(source,out);
config.neighborhoodSiteIds=anchors.SiteId; config.globalNetworkSizes=[];
config.objectiveBackend="cpu"; config.populationSize=12; config.functionEvaluationBudget=120;
config.numberOfRuns=2; config.monteCarloSamples=4; config.makePlots=false;
original=runRevisedPaperStudy(config);
config.masterDatabaseFile=revisedFile; config.clpsRevisedOnly=true;
revisedOut=fullfile(folder,"revisedStudy"); config.outputDirectory=revisedOut;
revised=runRevisedPaperStudy(config);
verifyEqual(testCase,original.status,"complete"); verifyEqual(testCase,revised.status,"complete");
originalCheckpoint=filereadBytes(fullfile(out,"study.mat"));
revisedCheckpoint=filereadBytes(fullfile(revisedOut,"clps_revised_study.mat"));
assets=fullfile(folder,"assets");
mkdir(assets);
writelines("old export",fullfile(assets,"optimizer_statistics.csv"));
writelines("old export",fullfile(assets,"selected_network_cross_scores.tex"));
writelines("preserve me",fullfile(assets,"unrelated.txt"));
originalNote=fileread(fullfile(assets,"unrelated.txt"));
report=postprocessClpsTerrainManuscript(out,assets,RevisedStudyDirectory=revisedOut,ClearGenerated=true);
verifyEqual(testCase,fileread(fullfile(assets,"unrelated.txt")),originalNote);
verifyFalse(testCase,isfile(fullfile(assets,"optimizer_statistics.csv")));
verifyFalse(testCase,isfile(fullfile(assets,"selected_network_cross_scores.tex")));
verifyEqual(testCase,filereadBytes(fullfile(out,"study.mat")),originalCheckpoint);
verifyEqual(testCase,filereadBytes(fullfile(revisedOut,"clps_revised_study.mat")),revisedCheckpoint);

% Validate the actual scientific outcomes, not merely the presence of a file.
stats=report.optimizerStatistics;
for d=1:2
    study=original; terrain="Synthetic";
    if d==2, study=revised; terrain="Reference"; end
    for p=["GA","PSO","ABC"]
        matches=study.cases(cellfun(@(v)v.domain=="clps" && v.optimizer==p,study.cases));
        row=stats(stats.Terrain==terrain & stats.Optimizer==p,:);
        expected=matches{1}.runObjectives;
        verifyEqual(testCase,row.Best,min(expected),'AbsTol',1e-10);
        verifyEqual(testCase,row.Median,median(expected),'AbsTol',1e-10);
        verifyEqual(testCase,row.IQR,diff(prctile(expected,[25 75])),'AbsTol',1e-10);
    end
end
changed=report.terrainStatistics;
verifyGreaterThan(testCase,changed.RmsDifferenceM(changed.SiteId=="BGM1"),0);
verifyEqual(testCase,changed.RmsDifferenceM(changed.SiteId~="BGM1"),zeros(2,1),'AbsTol',1e-9);
cross=report.crossScores;
verifyEqual(testCase,height(cross),3);
verifyEqual(testCase,cross.SyntheticOnSynthetic,cross.ReferenceOnSynthetic,'AbsTol',1e-10);
verifyEqual(testCase,cross.SyntheticOnReference,cross.ReferenceOnReference,'AbsTol',1e-10);
verifyEqual(testCase,cross.MaxShiftKm,zeros(3,1),'AbsTol',1e-9);
% The fixture has exactly one candidate per selected disk. The same network
% must be scored regardless of solver or label ordering.
verifyEqual(testCase,cross.UnchangedSites,3*ones(3,1));
screen=report.screening;
for terrain=["Synthetic","Reference"]
    for rso=1:no
        r=screen(screen.Terrain==terrain & screen.RSO==rso,:);
        verifyEqual(testCase,sum(r.Count),3*numel(times));
        verifyEqual(testCase,sum(r.Percent),100,'AbsTol',1e-10);
    end
end
% The horizon profiles must follow the selected network's saved site
% assignment, not the numeric ordering of candidate IDs.
network=report.screeningNetwork;
verifyEqual(testCase,network.SiteId,string(original.neighborhoodAnchors.SiteId(network.AnchorAssignment)));
profiles=readtable(report.workbook,"Sheet","HorizonProfiles","TextType","string");
for k=1:height(network)
    rows=profiles(profiles.SiteId==network.SiteId(k),:);
    verifyNotEmpty(testCase,rows);
    verifyEqual(testCase,unique(rows.MasterCandidateId),network.MasterCandidateId(k));
    verifyEqual(testCase,unique(rows.SiteLabel),network.SiteLabel(k));
    verifyEqual(testCase,sort(unique(rows.Terrain)),["Reference";"Synthetic"]);
end
verifyEqual(testCase,report.horizonStatistics.SiteId,network.SiteId);
horizonTex=fileread(fullfile(assets,"horizon_statistics.tex"));
for label=network.SiteLabel.'
    verifyTrue(testCase,contains(horizonTex,label));
end
changedScreen=readtable(report.workbook,"Sheet","RSOAcceptedChanges");
verifyEqual(testCase,changedScreen.DeltaPercentagePoints, ...
    100*(changedScreen.Gained-changedScreen.Lost)/(3*numel(times)),'AbsTol',1e-10);
% Re-open actual EPS exports and verify their bounding boxes and content.
for name=["dem_comparison","rso_measurement_screening","optimizer_convergence","horizon_profiles","observer_location_comparison"]
    bytes=filereadBytes(fullfile(assets,name+".eps"));
    verifyEqual(testCase,char(bytes(1:4).'),'%!PS');
    verifyGreaterThan(testCase,numel(bytes),1000);
    header=char(bytes(1:min(4096,numel(bytes))).');
    bounds=regexp(header,'%%BoundingBox:\s*(-?\d+)\s+(-?\d+)\s+(-?\d+)\s+(-?\d+)','tokens','once');
    verifyNotEmpty(testCase,bounds);
    if ~isempty(bounds)
        box=str2double(bounds);
        verifyGreaterThan(testCase,box(3:4)-box(1:2),[100 100]);
    end
end
% Read the combined workbook table instead of checking source strings.
combined=readtable(report.workbook,"Sheet","OptimizerPerformance","TextType","string");
verifyEqual(testCase,height(combined),6);
verifyEqual(testCase,combined.Best,report.combinedPerformance.Best,'AbsTol',1e-10);
verifyEqual(testCase,combined.PositionRMSE_m,report.combinedPerformance.PositionRMSE_m,'AbsTol',1e-10);
tex=fileread(fullfile(assets,"optimizer_tracking_performance.tex"));
verifyTrue(testCase,contains(tex,"Synthetic & GA"));
verifyTrue(testCase,contains(tex,"Reference & ABC"));
lines=splitlines(string(tex));
verifyEqual(testCase,nnz(endsWith(strtrim(lines),string(char([92 92])))),height(stats)+1);
listing=dir(assets); names=string({listing(~[listing.isdir]).name});
verifyTrue(testCase,all(endsWith(names,[".xlsx",".tex",".eps",".txt"])));
verifyFalse(testCase,isfile(fullfile(assets,"selected_network_placement.tex")));

end

function bytes=filereadBytes(file)
fid=fopen(file,"r"); cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
bytes=fread(fid,Inf,"*uint8");
end
