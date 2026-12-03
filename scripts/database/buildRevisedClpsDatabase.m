function outputFile = buildRevisedClpsDatabase(sourceFile,demFile,anchors,outputFile,preflightOnly)
% BUILDREVISEDCLPSDATABASE - Copy-on-write terrain update of an existing paper master.
% Preserve physical candidate IDs, frozen population/prior and untouched chunks.
arguments
    sourceFile (1,1) string
    demFile (1,1) string
    anchors table
    outputFile (1,1) string
    preflightOnly (1,1) logical = false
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
assert(~isempty(ids),"revisedClps:Candidates","No candidates in revised footprint.");
fprintf("Revised CLPS: %d search candidates, %d terrain-affected of %d global candidates.\n", ...
    nnz(distance<=100+1e-8),numel(ids),numel(lat));
[dem,model]=digitalElevationModel.loadTriaxialLunarDem(demFile,radius,24,48);
demReport=digitalElevationModel.checkDemCompatibility(model,lat(ids),lon(ids), ...
    struct("candidateSpacingKm",c.candidates.spacingKm,"moonRadiusKm",radius, ...
    "terrainRangeKm",c.terrain.maximumRangeKm,"terrainRangeStepKm",c.terrain.rangeStepKm, ...
    "azimuthStepRad",c.terrain.horizonAzimuthStepRad));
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
for k=affectedChunks(:).'
    selected=ids(database.candidates.chunkIndex(ids)==k);
    local=double(database.candidates.chunkLocalIndex(selected));
    original=double(database.candidates.originalChunkLocalIndex(selected));
    [az,horizon,~,elevation]=digitalElevationModel.buildMaximumTerrainHorizonDatabase( ...
        lat(selected),lon(selected),dem,c.terrain.maximumRangeKm,c.terrain.rangeStepKm, ...
        c.terrain.horizonAzimuthStepRad,radius);
    assert(isequal(az,database.terrain.horizonAzimuthsRad),"revisedClps:Azimuth","Original terrain azimuth grid differs.");
    availability=visibility(times,database.tracking.referenceStateHistories,earth,sun);
    source=string(chunks(k).filePath);
    destination=fullfile(folder,sprintf("revised_chunk_%04d.mat",k));
    assert(canonical(source)~=canonical(destination),"revisedClps:Output","Cannot overwrite source chunk.");
    [ok,message]=copyfile(source,destination,"f");
    assert(ok,"revisedClps:Copy","Cannot copy source chunk: %s",message);
    data=load(destination,"filteredAvailability","maximumTerrainElevationRad","sensorElevationsKm");
    filteredAvailability=data.filteredAvailability; filteredAvailability(local,:,:)=availability;
    maximumTerrainElevationRad=data.maximumTerrainElevationRad; maximumTerrainElevationRad(original,:)=horizon;
    sensorElevationsKm=data.sensorElevationsKm; sensorElevationsKm(original)=elevation;
    save(destination,"filteredAvailability","maximumTerrainElevationRad","sensorElevationsKm","-append");
    database.candidates.sensorElevationsKm(selected)=elevation;
    if isfield(database.visibility,"summary")
        database.visibility.summary.acceptedByCandidateObject(selected,:)=reshape(sum(availability,2),numel(selected),[]);
    end
    if isfield(database.candidates,"prefilter")
        [truthEarth,truthSun]=optimization.selectEphemerides(database,database.truth.times(:));
        [truthAvailability,geometric]=visibility(database.truth.times(:),database.truth.stateHistories,truthEarth,truthSun);
        filteredCountsByObject=reshape(sum(truthAvailability,2),numel(selected),[]);
        geometricCountsByObject=reshape(sum(geometric,2),numel(selected),[]);
        originalIds=database.candidates.originalIndices(selected);
        database.candidates.prefilter.filteredCountsByObject(originalIds,:)=filteredCountsByObject;
        database.candidates.prefilter.geometricCountsByObject(originalIds,:)=geometricCountsByObject;
        savedCounts=load(destination,"filteredCountsByObject","geometricCountsByObject");
        savedCounts.filteredCountsByObject(original,:)=filteredCountsByObject;
        savedCounts.geometricCountsByObject(original,:)=geometricCountsByObject;
        save(destination,"-struct","savedCounts","-append");
    end
    chunks(k).filePath=string(destination);
    fprintf("Updated chunk %d: %d candidates (original chunk preserved).\n",k,numel(selected));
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

    function [accepted,geometric] = visibility(t,states,e,s)
        [accepted,geometric]=optimization.buildFilteredVisibilityMasks(t,states, ...
            lat(selected),lon(selected),dem,az,horizon,e,s,c.visibility.minimumElevationRad, ...
            c.terrain.horizonMarginRad,c.visibility.earthRadiusKm,c.visibility.sunRadiusKm, ...
            c.visibility.sunMinimumAngularSeparationRad,radius,c.moon.theta0Rad, ...
            2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
    end
end

function path=canonical(path)
path=string(java.io.File(char(path)).getCanonicalPath());
end
