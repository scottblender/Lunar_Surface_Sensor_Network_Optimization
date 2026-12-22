function detailed=evaluateManuscriptOperationalNetworks(ctx)
% Evaluate the objective-minimizing full-LOLA networks on the repository's four
% representative spacecraft orbits; fixed noise policy, no optimization.
cache=fullfile(fileparts(ctx.options.FullStudy),"operational_spacecraft_full_lola");
if ~isfolder(cache), mkdir(cache); end
cases=ctx.best; a=load(ctx.study.config.masterDatabaseFile,"database"); source=a.database;
demFile=ctx.options.FullDem; d=dir(demFile); m=dir(ctx.study.config.masterDatabaseFile);
c=source.config; R=c.moon.radiusKm; mu=c.moon.muKm3S2; times=source.tracking.times(:);
referenceTime=source.prior.referenceTime;
[states,catalog]=rsoGeneration.operationalRsos(R,mu); no=size(states,2);
if no~=4, error("operational:Catalog","Expected the four representative spacecraft."); end
seed=ctx.study.config.ekf.measurementNoiseSeed;
signatureBase=struct("version","operational_lola_v1","source",string(ctx.study.config.masterDatabaseFile), ...
    "sourceDate",m.datenum,"sourceBytes",m.bytes,"dem",string(demFile),"demDate",d.datenum,"demBytes",d.bytes, ...
    "times",times,"prior",source.prior.initialCovariance,"states",states,"seed",seed);
ids=cell(height(cases),1); pending=false(height(cases),1); results=cell(height(cases),1);
for k=1:height(cases)
    selection=readtable(fullfile(ctx.options.FullStudy,cases.name(k),"selected_network.csv"));
    ids{k}=sort(selection.MasterCandidateId(:)); file=fullfile(cache,cases.name(k)+".mat");
    signature=signatureBase; signature.ids=ids{k};
    if isfile(file)
        b=load(file,"signature","row");
        if isequaln(b.signature,signature) && height(b.row)==no
            results{k}=b.row; continue
        end
    end
    pending(k)=true;
end
if any(pending)
    allIds=unique(vertcat(ids{pending}));
    lat=source.candidates.latitudesRad(allIds); lon=source.candidates.longitudesRad(allIds);
    [dem,~]=digitalElevationModel.loadTriaxialLunarDem(demFile,R);
    [az,horizon]=digitalElevationModel.buildMaximumTerrainHorizonDatabase(lat,lon,dem, ...
        c.terrain.maximumRangeKm,c.terrain.rangeStepKm,c.terrain.horizonAzimuthStepRad,R);
    if any(times<referenceTime), error("operational:Times","Tracking epochs precede initial state."); end
    propagationTimes=unique([referenceTime;times]); [~,indices]=ismember(times,propagationTimes);
    truth=zeros(6,numel(times),no);
    for j=1:no
        [~,x]=orbitDynamics.propagateLunarOrbit(states(:,j),propagationTimes,moonMu=mu);
        truth(:,:,j)=x(indices,:).';
    end
    [earth,sun]=optimization.selectEphemerides(source,times);
    gates=optimization.buildFilteredVisibilityDatabase(times,truth,lat,lon,dem,az,horizon,earth,sun, ...
        c.visibility.minimumElevationRad,c.terrain.horizonMarginRad,c.visibility.earthRadiusKm,c.visibility.sunRadiusKm, ...
        c.visibility.sunMinimumAngularSeparationRad,R,c.moon.theta0Rad,2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
    db=struct(); db.config=c;
    db.meta=struct("numberOfCandidates",numel(allIds),"numberOfObjects",no,"numberOfOptimizationEpochs",numel(times),"sharedSourceCandidateIds",allIds);
    db.candidates=struct("latitudesRad",lat,"longitudesRad",lon,"originalIndices",allIds);
    db.truth=struct("optimizationStateHistories",truth);
    db.prior=struct("referenceTime",referenceTime,"initialCovariance",source.prior.initialCovariance,"initialStates",states);
    db.tracking=struct("times",times); db.visibility=struct("filteredAvailability",gates);
    db.measurement=source.measurement; db.estimation=source.estimation; db.estimation.objectWeights=ones(no,1);
    for k=find(pending).'
        [ok,local]=ismember(ids{k},allIds);
        if ~all(ok), error("operational:Remap","Cannot identify selected network."); end
        fprintf("Operational representative spacecraft EKF: %s\n",cases.name(k));
        validation=optimization.validateNetworkEkf(db,local(:),struct("measurementNoiseSeed",seed,"demFile",demFile));
        obs=reshape(any(gates(local,:,:),1),numel(times),no);
        pct=100*mean(obs,1).'; gap=zeros(no,1);
        for j=1:no
            transitions=diff([true;obs(:,j);true]); starts=find(transitions==-1); ends=find(transitions==1);
            if ~isempty(starts), gap(j)=max(ends-starts)*median(diff(times))/60; end
        end
        row=table(repmat(cases.name(k),no,1),repmat(cases.domain(k),no,1),repmat(cases.networkSize(k),no,1), ...
            repmat(cases.optimizer(k),no,1),string(catalog.Name(:)),1000*validation.rmsPositionErrorKm(:), ...
            1e6*validation.rmsVelocityErrorKmS(:),1000*mean(validation.positionThreeSigmaNormsKm,1).',pct,gap,validation.measurementUpdateCounts(:), ...
            'VariableNames',{'Case','Domain','NetworkSize','Solver','Spacecraft','PositionRmseM','VelocityRmseMmS','PositionThreeSigmaM','ObservableEpochPercent','MaxGapMinutes','MeasurementUpdates'});
        if any(~isfinite(row{:,6:end}),"all"), error("operational:Numerics","Nonfinite validation metrics."); end
        signature=signatureBase; signature.ids=ids{k};
        file=fullfile(cache,cases.name(k)+".mat"); tmp=file+".tmp.mat";
        save(tmp,"signature","row","validation","catalog","-v7.3"); movefile(tmp,file,"f");
        results{k}=row;
    end
end
detailed=vertcat(results{:}); writetable(detailed,fullfile(ctx.out,"operational_spacecraft_results.csv"));
writetable(catalog,fullfile(ctx.out,"operational_spacecraft_catalog.csv"));
end
