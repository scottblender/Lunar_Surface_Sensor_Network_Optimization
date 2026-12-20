function [db,indices,source]=conferenceDatabase(south,polar,requested,syn,stage)
% Use a verified original database or reconstruct only the winning sites.
% An explicit selection must work. Never replace or modify a saved database.
if requested~=""
    [db,indices]=readOriginal(requested,south);
    source=requested;
    return
end
folder=south.configuration.resultsDirectory;
files=[fullfile(folder,"optimization_database.mat"), ...
    fullfile(folder,"archive","optimization_database.mat")];
% Also check the parent of optimization_runs in relocated archives.
for summary=south.studySummaryFiles(:).'
    runFolder=fileparts(fileparts(summary));
    [parent,name]=fileparts(runFolder);
    if name=="optimization_runs" || startsWith(name,"optimization_runs_archive_")
        files(end+1)=fullfile(parent,"optimization_database.mat"); %#ok<AGROW>
    end
end
for file=unique(files(isfile(files)),"stable")
    % The original unchunked Jacobian array alone can exceed 32 GiB.
    % Avoid materializing an entire monolithic archive for a few networks.
    try
        info=whos("-file",file,"database");
        if ~isempty(info) && info.bytes>4*1024^3
            fprintf("Skipping large archive %s (%.1f GiB). Using the selected sites instead.\n", ...
                file,info.bytes/1024^3);
            continue
        end
        [db,indices]=readOriginal(file,south);
        source=file;
        return
    catch err
        fprintf("Skipping %s (%s)\n",file,err.message);
    end
end

xy=conferenceWinningSites(south,polar);
fprintf("Reconstructing the AAS model in memory for %d distinct winning sites.\n",size(xy,1));
[dem,model]=digitalElevationModel.loadTriaxialLunarDem(syn,1737.4,24,48);
config=productionDatabaseConfiguration(syn,model,stage);
config.outputFile="";
config.study.objectiveModes=["information","coverage"];
config.candidates.latitudeBandRad=deg2rad([-90 0]);
config.candidates.customLatitudesRad=xy(:,1);
config.candidates.customLongitudesRad=xy(:,2);
config.candidateFilter.enabled=false;
config.chunking.enabled=false;
config.chunking.useParallel=false;
config.chunking.jacobianStorage="full";
db=optimization.buildOptimizationDatabase(dem,config);
assert(db.meta.numberOfCandidates==size(xy,1),"AAS:SiteCount", ...
    "Selected-site reconstruction changed the requested site count.");
indices=verifyNetworks(db,south,false);
% Polar winners are checked against their own grid in conferencePolarScores.
source="Reconstructed from September winners and "+syn;
end

function [db,indices]=readOriginal(file,south)
data=load(file,"database");
assert(isfield(data,"database") && data.database.meta.numberOfCandidates==84794, ...
    "AAS:Database","Expected the 84,794-site southern conference database.");
db=data.database;
if isfield(db.terrain,"candidateChunks") && ~isempty(db.terrain.candidateChunks)
    assert(all(isfile(string({db.terrain.candidateChunks.filePath}))), ...
        "AAS:Terrain","Original terrain chunks unavailable.");
end
indices=verifyNetworks(db,south,true);
end

function indices=verifyNetworks(db,campaign,original)
assert(db.meta.numberOfObjects==20 && numel(db.tracking.times)==432 && ...
    all(abs(diff(db.tracking.times(:))-600)<1e-6), ...
    "AAS:Epochs","Expected 20 design RSOs and 432 ten-minute epochs.");
indices=cell(size(campaign.studies));
for k=1:numel(indices)
    s=campaign.studies{k}; b=s.runStates{s.overallBestRunIndex};
    [ids,exact]=optimization.matchCandidateLocations(db, ...
        double(b.bestSensorLatitudesRad(:)),double(b.bestSensorLongitudesRad(:)));
    assert(exact && numel(unique(ids))==s.config.networkSize && ...
        (~original || isequal(ids,double(s.overallBestSensorIndices(:)))), ...
        "AAS:Remap","Site coordinates disagree with %s.",campaign.studySummaryFiles(k));
    [cost,d]=optimization.networkObjective(ids,db,s.config.objectiveMode);
    saved=double([s.overallBestObjective b.bestInformationScore b.bestCoverageScore]);
    actual=[cost d.informationScore d.coverageScore];
    assert(d.feasible && all(abs(actual-saved)<1e-6),"AAS:Scores", ...
        "Cost, information or coverage differs for %s. Expected %s, obtained %s. Check the original DEM and campaign.", ...
        campaign.studySummaryFiles(k),mat2str(saved,12),mat2str(actual,12));
    indices{k}=ids;
end
end
