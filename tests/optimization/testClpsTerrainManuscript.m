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
revised=runRevisedPaperStudy(config);
verifyEqual(testCase,original.status,"complete"); verifyEqual(testCase,revised.status,"complete");
originalCheckpoint=filereadBytes(fullfile(out,"study.mat"));
revisedCheckpoint=filereadBytes(fullfile(out,"clps_revised_study.mat"));
assets=fullfile(folder,"assets");
report=postprocessClpsTerrainManuscript(out,assets);
verifyEqual(testCase,filereadBytes(fullfile(out,"study.mat")),originalCheckpoint);
verifyEqual(testCase,filereadBytes(fullfile(out,"clps_revised_study.mat")),revisedCheckpoint);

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
changedScreen=readtable(fullfile(assets,"rso_accepted_changes.csv"));
verifyEqual(testCase,changedScreen.DeltaPercentagePoints, ...
    100*(changedScreen.Gained-changedScreen.Lost)/(3*numel(times)),'AbsTol',1e-10);
% Re-open real exported images and confirm they have substantial dimensions.
for name=["dem_comparison","rso_measurement_screening","optimizer_convergence","horizon_profiles"]
    png=imfinfo(fullfile(assets,name+".png"));
    verifyGreaterThan(testCase,png.Width,1000); verifyGreaterThan(testCase,png.Height,500);
    bytes=filereadBytes(fullfile(assets,name+".pdf"));
    verifyEqual(testCase,char(bytes(1:4).'),'%PDF');
end
% Confirm numerical tables can be consumed by the manuscript.
csv=readtable(fullfile(assets,"selected_network_cross_scores.csv"),"TextType","string");
verifyEqual(testCase,csv.SyntheticOnReference,cross.SyntheticOnReference,'AbsTol',1e-10);
tex=fileread(fullfile(assets,"optimizer_statistics.tex"));
verifyTrue(testCase,contains(tex,"Synthetic & GA"));
verifyTrue(testCase,contains(tex,"Reference & ABC"));
verifyEqual(testCase,numel(strfind(tex,char([92 92]))),height(stats)+1);
end

function bytes=filereadBytes(file)
fid=fopen(file,"r"); cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
bytes=fread(fid,Inf,"*uint8");
end
