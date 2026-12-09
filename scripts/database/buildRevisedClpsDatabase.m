function outputFile = buildRevisedClpsDatabase(sourceFile,demFile,anchors,outputFile,preflightOnly,useParallel,maxWorkers,fullTerrain)
% BUILDREVISEDCLPSDATABASE - Copy-on-write terrain update of an existing paper master.
% Preserve physical candidate IDs, frozen population/prior and untouched chunks.
arguments
    sourceFile (1,1) string
    demFile (1,1) string
    anchors table
    outputFile (1,1) string
    preflightOnly (1,1) logical = false
    useParallel (1,1) logical = false
    maxWorkers (1,1) double {mustBeInteger,mustBePositive,mustBeFinite} = 2
    fullTerrain (1,1) logical = false
end
sourceFile=canonical(sourceFile); demFile=canonical(demFile); outputFile=canonical(outputFile);
assert(sourceFile~=outputFile,"revisedClps:Output","Choose a separate revised manifest.");
saved=load(sourceFile,"database"); database=saved.database;
assert(database.config.domainComparison.domain=="paper_shared" && ...
    database.meta.measurementJacobianStorage=="on_demand" && ...
    ~isempty(database.visibility.candidateChunks),"revisedClps:Source","Use the existing on-demand paper_shared master.");
assert(height(anchors)==3 && numel(unique(anchors.SiteId))==3,"revisedClps:Anchors","Supply the original three CLPS centers.");
sites=database.config.domainComparison.sites;
[found,columns]=ismember(string(anchors.SiteId),sites.SiteId);
assert(all(found),"revisedClps:Anchors","Original centers are missing from the master.");
sites=sites(columns,:);
assert(all(abs(anchors.LatitudeDeg-sites.LatitudeDeg)<1e-8 & ...
    abs(mod(anchors.LongitudeDeg-sites.LongitudeDeg+180,360)-180)<1e-8), ...
    "revisedClps:Anchors","Original center coordinates differ from the master.");
c=database.config; radius=c.moon.radiusKm;
lat=database.candidates.latitudesRad(:); lon=database.candidates.longitudesRad(:);
distance=inf(size(lat));
for k=1:height(sites)
    a=sin((lat-deg2rad(sites.LatitudeDeg(k)))/2).^2 + ...
        cos(lat).*cosd(sites.LatitudeDeg(k)).*sin((lon-deg2rad(sites.LongitudeDeg(k)))/2).^2;
    distance=min(distance,2*radius*asin(sqrt(min(1,max(0,a)))));
end
% Outside the search disks, only observers whose horizon footprint overlaps
% a revised disk need updating. The optimizer itself still uses 100 km.
ids=find(distance<=100+c.terrain.maximumRangeKm+1e-8);
% A globally different DEM must update every retained candidate, including
% those used only by the global random benchmark. The grid stays frozen.
if fullTerrain, ids=(1:numel(lat)).'; end
assert(~isempty(ids),"revisedClps:Candidates","No candidates in revised footprint.");
fprintf("Revised CLPS: %d search candidates, %d terrain-affected of %d global candidates.\n", ...
    nnz(distance<=100+1e-8),numel(ids),numel(lat));
[dem,model]=digitalElevationModel.loadTriaxialLunarDem(demFile,radius,24,48);
demReport=digitalElevationModel.checkDemCompatibility(model,lat(ids),lon(ids), ...
    struct("candidateSpacingKm",c.candidates.spacingKm,"moonRadiusKm",radius, ...
    "terrainRangeKm",c.terrain.maximumRangeKm,"terrainRangeStepKm",c.terrain.rangeStepKm, ...
    "azimuthStepRad",c.terrain.horizonAzimuthStepRad));
if useParallel
    assert(~isempty(ver('parallel')),"revisedClps:Toolbox","Parallel Computing Toolbox is required.");
end
fprintf("Revised chunk updates: parallel=%d, max workers=%d.\n",useParallel,maxWorkers);
if preflightOnly, return; end

% Guard resume against changes to the base manifest, source DEM or selected centers.
inputs=[sourceFile;demFile;string({database.visibility.candidateChunks.filePath}).'];
identity=struct("inputs",inputs,"bytes",zeros(size(inputs)),"modified",zeros(size(inputs)), ...
    "siteIds",string(anchors.SiteId(:)),"affectedIds",ids,"implementation",fileread(string(mfilename("fullpath"))+".m"));
for k=1:numel(inputs)
    info=dir(inputs(k));
    assert(isscalar(info) && ~info.isdir,"revisedClps:Input","Missing input: %s",inputs(k));
    identity.bytes(k)=info.bytes; identity.modified(k)=info.datenum;
end
if isfile(outputFile)
    previous=load(outputFile,"database");
    assert(isfield(previous.database.meta,"revisedClpsIdentity") && ...
        isequaln(previous.database.meta.revisedClpsIdentity,identity), ...
        "revisedClps:ResumeMismatch","Revised inputs changed; use a fresh output directory.");
    assert(all(isfile(string({previous.database.visibility.candidateChunks.filePath}))), ...
        "revisedClps:MissingChunk","A revised manifest references a missing chunk.");
    fprintf("Reusing completed revised CLPS manifest: %s\n",outputFile);
    return
end
folder=fileparts(outputFile);
if ~isfolder(folder), mkdir(folder); end
lock=java.io.File(char(fullfile(folder,"revision.lock")));
assert(lock.createNewFile(), ...
    "revisedClps:Locked","A revision is running or a stale revision.lock exists.");
lockCleanup=onCleanup(@()delete(fullfile(folder,"revision.lock"))); %#ok<NASGU>
chunks=database.visibility.candidateChunks;
affectedChunks=unique(double(database.candidates.chunkIndex(ids)));
times=database.tracking.times(:);
[earth,sun]=optimization.selectEphemerides(database,times);
context=struct("terrain",c.terrain,"moon",c.moon,"visibility",c.visibility, ...
    "azimuths",database.terrain.horizonAzimuthsRad,"times",times, ...
    "states",database.tracking.referenceStateHistories,"earth",earth,"sun",sun, ...
    "hasPrefilter",isfield(database.candidates,"prefilter"));
if context.hasPrefilter
    context.truthTimes=database.truth.times(:);
    context.truthStates=database.truth.stateHistories;
    [context.truthEarth,context.truthSun]=optimization.selectEphemerides(database,context.truthTimes);
end
tasks=cell(numel(affectedChunks),1); results=cell(size(tasks));
for j=1:numel(affectedChunks)
    k=affectedChunks(j);
    selected=ids(database.candidates.chunkIndex(ids)==k);
    tasks{j}=struct("chunk",k,"ids",selected,"lat",lat(selected),"lon",lon(selected), ...
        "local",double(database.candidates.chunkLocalIndex(selected)), ...
        "original",double(database.candidates.originalChunkLocalIndex(selected)), ...
        "source",string(chunks(k).filePath), ...
        "destination",fullfile(folder,sprintf("revised_chunk_%04d.mat",k)));
end
% Each worker owns a different destination chunk. Only the client merges
% compact candidate summaries into the global manifest.
poolCleanup=[]; %#ok<NASGU>
if useParallel
    workers=min(maxWorkers,numel(tasks));
    pool=gcp('nocreate');
    if isempty(pool)
        pool=parpool('Processes',workers);
        poolCleanup=onCleanup(@()delete(pool));
    else
        assert(~isa(pool,'parallel.ThreadPool') && pool.NumWorkers<=maxWorkers, ...
            "revisedClps:Pool","Use a process pool within the requested worker limit.");
    end
    parfor (j=1:numel(tasks),workers)
        results{j}=updateOneChunk(tasks{j},dem,context);
    end
else
    for j=1:numel(tasks)
        results{j}=updateOneChunk(tasks{j},dem,context);
    end
end
% Release the worker copies of the DEM before the GPU optimization starts.
clear poolCleanup
for j=1:numel(tasks)
    task=tasks{j}; result=results{j}; selected=task.ids;
    database.candidates.sensorElevationsKm(selected)=result.elevation;
    if isfield(database.visibility,"summary")
        database.visibility.summary.acceptedByCandidateObject(selected,:)=result.acceptedCounts;
    end
    if context.hasPrefilter
        originalIds=database.candidates.originalIndices(selected);
        database.candidates.prefilter.filteredCountsByObject(originalIds,:)=result.filteredCounts;
        database.candidates.prefilter.geometricCountsByObject(originalIds,:)=result.geometricCounts;
    end
    chunks(task.chunk).filePath=string(task.destination);
end
database.visibility.candidateChunks=chunks;
database.terrain.candidateChunks=chunks;
database.tracking.measurementJacobianChunks=chunks;
if isfield(database.visibility,"summary")
    counts=database.visibility.summary.acceptedByCandidateObject;
    database.visibility.summary.acceptedByObject=sum(counts,1).';
    database.visibility.summary.totalAccepted=sum(counts,"all");
end
database.meta.demSource=demFile; database.config.demSource=demFile;
database.config.demModel=model; database.config.outputFile=outputFile;
database.config.domainComparison.demCompatibility=demReport;
database.meta.revisedClpsIdentity=identity;
temporary=string(tempname(folder))+".mat";
save(temporary,"database","-v7.3");
[ok,message]=movefile(temporary,outputFile,"f");
assert(ok,"revisedClps:Save","Cannot commit revised manifest: %s",message);
fprintf("Saved revised CLPS manifest: %s\n",outputFile);

end

function result=updateOneChunk(task,dem,c)
radius=c.moon.radiusKm;
[az,horizon,~,elevation]=digitalElevationModel.buildMaximumTerrainHorizonDatabase( ...
    task.lat,task.lon,dem,c.terrain.maximumRangeKm,c.terrain.rangeStepKm, ...
    c.terrain.horizonAzimuthStepRad,radius);
assert(isequal(az,c.azimuths),"revisedClps:Azimuth","Original terrain azimuth grid differs.");
availability=visibility(c.times,c.states,c.earth,c.sun);
assert(canonical(task.source)~=canonical(task.destination),"revisedClps:Output","Cannot overwrite source chunk.");
[ok,message]=copyfile(task.source,task.destination,"f");
assert(ok,"revisedClps:Copy","Cannot copy source chunk: %s",message);
data=load(task.destination,"filteredAvailability","maximumTerrainElevationRad","sensorElevationsKm");
filteredAvailability=data.filteredAvailability; filteredAvailability(task.local,:,:)=availability;
maximumTerrainElevationRad=data.maximumTerrainElevationRad; maximumTerrainElevationRad(task.original,:)=horizon;
sensorElevationsKm=data.sensorElevationsKm; sensorElevationsKm(task.original)=elevation;
save(task.destination,"filteredAvailability","maximumTerrainElevationRad","sensorElevationsKm","-append");
result=struct("elevation",elevation,"acceptedCounts",reshape(sum(availability,2),numel(task.ids),[]));
if c.hasPrefilter
    [truthAvailability,geometric]=visibility(c.truthTimes,c.truthStates,c.truthEarth,c.truthSun);
    result.filteredCounts=reshape(sum(truthAvailability,2),numel(task.ids),[]);
    result.geometricCounts=reshape(sum(geometric,2),numel(task.ids),[]);
    savedCounts=load(task.destination,"filteredCountsByObject","geometricCountsByObject");
    savedCounts.filteredCountsByObject(task.original,:)=result.filteredCounts;
    savedCounts.geometricCountsByObject(task.original,:)=result.geometricCounts;
    save(task.destination,"-struct","savedCounts","-append");
end
fprintf("Updated chunk %d: %d candidates (original chunk preserved).\n",task.chunk,numel(task.ids));

    function [accepted,geometric]=visibility(t,states,e,s)
        [accepted,geometric]=optimization.buildFilteredVisibilityMasks(t,states, ...
            task.lat,task.lon,dem,az,horizon,e,s,c.visibility.minimumElevationRad, ...
            c.terrain.horizonMarginRad,c.visibility.earthRadiusKm,c.visibility.sunRadiusKm, ...
            c.visibility.sunMinimumAngularSeparationRad,radius,c.moon.theta0Rad, ...
            2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
    end
end

function path=canonical(path)
path=string(java.io.File(char(path)).getCanonicalPath());
end
