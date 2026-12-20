function scores=conferencePolarScores(polar,db,cfg)
% Evaluate the original September 15 selections on the southern reference
% model. This is a transfer of fixed networks, not a new optimization.
[gridLat,gridLon]=digitalElevationModel.buildCandidateSensorGrid( ...
    deg2rad([-90 -75]),[0 2*pi],15,1737.4);
n=numel(polar.studies);
mode=strings(n,1); sizes=zeros(n,1); saved=zeros(n,3); common=zeros(n,3);
for k=1:n
    s=polar.studies{k}; b=s.runStates{s.overallBestRunIndex};
    mode(k)=lower(string(s.config.objectiveMode)); sizes(k)=s.config.networkSize;
    lat=double(b.bestSensorLatitudesRad(:)); lon=double(b.bestSensorLongitudesRad(:));
    original=double(s.overallBestSensorIndices(:));
    % Check the archived selection against its own grid. The southern grid
    % has a different final latitude ring, so never reuse polar indices.
    assert(numel(original)==sizes(k) && numel(unique(original))==sizes(k) && ...
        all(original==fix(original) & original>=1 & original<=numel(gridLat)) && ...
        numel(lat)==sizes(k) && numel(lon)==sizes(k) && ...
        all(abs(lat-gridLat(original))<1e-10) && ...
        all(abs(atan2(sin(lon-gridLon(original)),cos(lon-gridLon(original))))<1e-10), ...
        "AAS:PolarSites","Invalid polar candidate IDs or coordinates for %s N=%d.",mode(k),sizes(k));
    saved(k,:)=[s.overallBestObjective b.bestInformationScore b.bestCoverageScore];
    metric=2+(mode(k)=="coverage");
    assert(all(isfinite(saved(k,:))) && abs(saved(k,1)+saved(k,metric))<1e-6 && ...
        abs(s.bestObjectives(s.overallBestRunIndex)-saved(k,1))<1e-6, ...
        "AAS:PolarArchive","Inconsistent saved cost or scores for %s N=%d.",mode(k),sizes(k));
    [ids,exact]=optimization.matchCandidateLocations(db,lat,lon);
    if exact
        assert(numel(unique(ids))==sizes(k),"AAS:Remap","Duplicate polar site.");
        [cost,d]=optimization.networkObjective(ids,db,mode(k));
    else
        % An archived southern database can omit the -75 degree boundary.
        [cost,d]=scoreAtLocations(db,lat,lon,mode(k),cfg);
    end
    common(k,:)=[cost d.informationScore d.coverageScore];
    assert(d.feasible && all(isfinite(common(k,:))) && ...
        abs(cost+common(k,metric))<1e-6 && d.coverageScore>=0 && ...
        d.coverageScore<=numel(db.tracking.times)+1e-6, ...
        "AAS:PolarEvaluation","Invalid reference-model evaluation for %s N=%d.",mode(k),sizes(k));
end
scores=table(mode,sizes,saved(:,1),common(:,1),saved(:,2),common(:,2), ...
    common(:,2)-saved(:,2),saved(:,3),common(:,3),common(:,3)-saved(:,3), ...
    any(abs(common-saved)>=1e-6,2),VariableNames=["Objective","Sensors", ...
    "SavedCost","CommonCost","SavedInformation","CommonInformation", ...
    "DeltaInformation","SavedCoverage","CommonCoverage","DeltaCoverage","Changed"]);
end

function [cost,d]=scoreAtLocations(db,lat,lon,mode,cfg)
% Preserve the same targets, prior, dynamics and measurement model. Replace
% only the site-specific arrays with data at the exact polar coordinates.
av=optimization.buildFilteredVisibilityAtLocations(db,lat,lon,cfg);
dem=digitalElevationModel.loadTriaxialLunarDem(cfg.demFile,db.config.moon.radiusKm,24,48);
db.meta.numberOfCandidates=numel(lat);
db.candidates.latitudesRad=lat;
db.candidates.longitudesRad=lon;
db.candidates.sensorElevationsKm=dem(lat,lon);
db.visibility.candidateChunks=struct([]);
db.visibility.filteredAvailability=av;
db.tracking.measurementJacobianChunks=struct([]);
ids=(1:numel(lat)).';
db.tracking.measurementJacobianHistories=optimization.computeSelectedJacobians(db,ids);
[cost,d]=optimization.networkObjective(ids,db,mode);
end
