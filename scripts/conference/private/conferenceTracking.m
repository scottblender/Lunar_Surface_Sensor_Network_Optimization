function results=conferenceTracking(south,dem,cfg,out)
% Reuse the exact selected AAS networks. Never search the journal result tree.
indices=cellfun(@(s)double(s.overallBestSensorIndices(:)),south.studies,UniformOutput=false);
allIds=unique(vertcat(indices{:}));
op=buildOperationalDatabase(south.database,allIds,dem);
for kind=1:2
    if kind==1
        db=south.database; names=compose("%02d",(1:20).'); id="12"; field="design";
    else
        db=op; names=string(op.rso.catalog.Name(:)); id="17"; field="operational";
    end
    n=numel(names); rmse=zeros(n,8); obs=rmse; gaps=rmse;
    for k=1:8
        selected=indices{k};
        if kind==2
            [found,selected]=ismember(selected,allIds);
            assert(all(found),"AAS:Remap","Operational candidate remapping failed.");
        end
        v=optimization.validateNetworkEkf(db,selected, ...
            struct("measurementNoiseSeed",cfg.measurementNoiseSeed,"demFile",cfg.demFile));
        rmse(:,k)=1000*v.rmsPositionErrorKm(:);
        epochs=numel(db.tracking.times);
        seen=reshape(any(reshape(v.measurementAvailable,numel(selected),epochs,n),1),epochs,n);
        obs(:,k)=100*mean(seen,1).';
        for j=1:n
            gaps(j,k)=max(diff(find([true;seen(:,j);true]))-1)*median(diff(db.tracking.times))/60;
        end
    end
    results.(field)=struct("names",names,"rmseM",rmse,"observablePercent",obs, ...
        "maximumGapMinutes",gaps,"columns",["I3","I5","I7","I10","C3","C5","C7","C10"]);
    heatmaps(rmse,obs,names,out,id);
    if kind==2
        fprintf("\nOperational cases (N_s = 10, information).\n");
        disp(table(names(:),obs(:,4),gaps(:,4),VariableNames=["Target","ObservablePercent","MaxGapMinutes"]));
    end
end
end

function heatmaps(rmse,obs,names,out,id)
assert(all(isfinite(rmse) & rmse>=0,"all") && any(rmse>0,"all"), ...
    "AAS:EKF","Unexpected position RMSE.");
n=numel(names); positive=rmse(rmse>0);
lo=floor(log10(min(positive))); hi=max(lo+1,ceil(log10(max(positive))));
[fig,L]=journalFigure(1,2,7.25,2.24+2.42*(n>4)); L.TileSpacing="compact"; L.Padding="compact";
for j=1:2
    ax=nexttile(L);
    if j==1
        imagesc(ax,log10(max(rmse,realmin)),[lo hi]); title(ax,"(a) Position RMSE (m)");
        cb=colorbar(ax); cb.Ticks=lo:max(1,ceil((hi-lo)/6)):hi;
        cb.TickLabels=compose("%.4g",10.^cb.Ticks);
    else
        imagesc(ax,obs,[0 100]); title(ax,"(b) Observable epochs (%)");
        cb=colorbar(ax); cb.Ticks=0:25:100;
    end
    colormap(ax,turbo(256)); cb.FontSize=9;
    xticks(ax,1:8); xticklabels(ax,["I3","I5","I7","I10","C3","C5","C7","C10"]);
    xtickangle(ax,0); yticks(ax,1:n); yticklabels(ax,names);
    if j==2, yticklabels(ax,[]); elseif n>4, ylabel(ax,"Design RSO"); end
    journalAxes(ax); ax.FontSize=9; ax.XAxis.FontSize=8.5;
    xline(ax,4.5,"w-",LineWidth=1.5);
end
xlabel(L,"Network size by objective  (I = information, C = coverage)",FontName="Arial",FontSize=10);
aasExport(fig,out,id,true);
end

% Adapted from archive/scripts/validation/evaluateOperationalRsoNetworks.
function operationalDatabase = buildOperationalDatabase(sourceDatabase,originalIndices,dem)
moonRadius = sourceDatabase.config.moon.radiusKm;
moonMu = sourceDatabase.config.moon.muKm3S2;
theta0 = sourceDatabase.config.moon.theta0Rad;
moonAngularRate = 2*pi/sourceDatabase.config.moon.siderealPeriodSeconds;

[initialStates,rsoCatalog] = rsoGeneration.operationalRsos(moonRadius,moonMu);
numberOfObjects = size(initialStates,2);
trackingTimes = sourceDatabase.tracking.times(:);
numberOfTimes = numel(trackingTimes);
referenceTime = sourceDatabase.prior.referenceTime;
assert(all(trackingTimes > referenceTime), ...
    "Operational validation expects tracking epochs after the reference time.");

truthStateHistories = nan(6,numberOfTimes,numberOfObjects);
propagationTimes = [referenceTime;trackingTimes];
for objectIndex = 1:numberOfObjects
    [returnedTimes,returnedStates] = orbitDynamics.propagateLunarOrbit( ...
        initialStates(:,objectIndex),propagationTimes,moonMu=moonMu);
    assert(max(abs(returnedTimes-propagationTimes)) < 1e-8, ...
        "Operational truth propagation changed the requested time grid.");
    truthStateHistories(:,:,objectIndex) = returnedStates(2:end,:).';
end

[earthPositions,sunPositions] = optimization.selectEphemerides(sourceDatabase,trackingTimes);
latitudes = sourceDatabase.candidates.latitudesRad(originalIndices);
longitudes = sourceDatabase.candidates.longitudesRad(originalIndices);
horizonAzimuths = sourceDatabase.terrain.horizonAzimuthsRad;

if isfield(sourceDatabase.terrain,"candidateChunks") && ...
        ~isempty(sourceDatabase.terrain.candidateChunks)
    maximumTerrainElevation = ...
        optimization.loadChunkedCandidateData( ...
            sourceDatabase,double(originalIndices(:)), ...
            "maximumTerrainElevationRad");
else
    maximumTerrainElevation = ...
        sourceDatabase.terrain.maximumTerrainElevationRad(originalIndices,:);
end

sunKeepout = sourceDatabase.config.visibility.minimumAngularSeparationRad;
if isfield(sourceDatabase.config.visibility,"sunMinimumAngularSeparationRad")
    sunKeepout = sourceDatabase.config.visibility.sunMinimumAngularSeparationRad;
end
earthKeepout = sunKeepout;
if isfield(sourceDatabase.config.visibility,"earthMinimumAngularSeparationRad")
    earthKeepout = sourceDatabase.config.visibility.earthMinimumAngularSeparationRad;
end

[filteredAvailability,visibilityDiagnostics] = ...
    optimization.buildFilteredVisibilityDatabase( ...
        trackingTimes,truthStateHistories,latitudes,longitudes,dem, ...
        horizonAzimuths,maximumTerrainElevation,earthPositions,sunPositions, ...
        sourceDatabase.config.visibility.minimumElevationRad, ...
        sourceDatabase.config.terrain.horizonMarginRad, ...
        sourceDatabase.config.visibility.earthRadiusKm, ...
        sourceDatabase.config.visibility.sunRadiusKm, ...
        sunKeepout,moonRadius,theta0,moonAngularRate,earthKeepout);

operationalDatabase = struct();
operationalDatabase.meta = struct( ...
    "version","operational_rso_validation_database_v1", ...
    "numberOfCandidates",numel(originalIndices), ...
    "numberOfObjects",numberOfObjects, ...
    "numberOfOptimizationEpochs",numberOfTimes);
operationalDatabase.config = sourceDatabase.config;
operationalDatabase.candidates = struct();
operationalDatabase.candidates.latitudesRad = latitudes;
operationalDatabase.candidates.longitudesRad = longitudes;
operationalDatabase.candidates.originalIndices = originalIndices(:);
operationalDatabase.truth = struct();
operationalDatabase.truth.optimizationStateHistories = truthStateHistories;
operationalDatabase.prior = struct();
operationalDatabase.prior.referenceTime = referenceTime;
operationalDatabase.prior.initialCovariance = sourceDatabase.prior.initialCovariance;
operationalDatabase.prior.initialStates = initialStates;
operationalDatabase.tracking = struct();
operationalDatabase.tracking.times = trackingTimes;
operationalDatabase.visibility = struct();
operationalDatabase.visibility.filteredAvailability = filteredAvailability;
operationalDatabase.visibility.geometricAvailability = ...
    visibilityDiagnostics.geometricAvailability;
operationalDatabase.visibility.terrainAvailability = ...
    visibilityDiagnostics.terrainAvailability;
operationalDatabase.measurement = sourceDatabase.measurement;
operationalDatabase.estimation = sourceDatabase.estimation;
operationalDatabase.estimation.objectWeights = ones(numberOfObjects,1);
operationalDatabase.rso = struct();
operationalDatabase.rso.catalog = rsoCatalog;
operationalDatabase.rso.initialStatesMoonInertial = initialStates;
end
