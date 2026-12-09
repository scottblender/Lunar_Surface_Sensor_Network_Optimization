function report=postprocessClpsTerrainManuscript(studyDirectory,outputDirectory,options)
% POSTPROCESSCLPSTERRAINMANUSCRIPT - Publication assets for the paired CLPS DEM study.
% Reads finished campaigns only; no optimization, EKF reruns or database writes.
arguments
    studyDirectory (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    outputDirectory (1,1) string = ""
    options.ClearGenerated (1,1) logical = false
    options.RevisedStudyDirectory (1,1) string = ""
end
if options.RevisedStudyDirectory=="", options.RevisedStudyDirectory=studyDirectory; end
if outputDirectory=="", outputDirectory=fullfile(options.RevisedStudyDirectory,"clps_manuscript"); end
folders=[studyDirectory options.RevisedStudyDirectory];
old=load(fullfile(studyDirectory,"study.mat"),"study"); old=old.study;
new=load(fullfile(folders(2),"clps_revised_study.mat"),"study"); new=new.study;
assert(old.status=="complete" && new.status=="complete","clpsPaper:Incomplete","Finish both studies first.");
solvers=["GA","PSO","ABC"]; terrain=["Synthetic","Reference"];
studies={old,new}; db=cell(1,2); dem=cell(1,2); model=cell(1,2);
cases=cell(2,3); selections=cell(2,3); runs=cell(2,3); runLocations=cell(2,3);
anchors=old.neighborhoodAnchors;
assert(height(anchors)==3 && isequal(sort(string(anchors.SiteId)),sort(string(new.neighborhoodAnchors.SiteId))), ...
    "clpsPaper:Anchors","Both studies must use the same three anchor sites.");
[~,anchorOrder]=ismember(string(anchors.SiteId),string(new.neighborhoodAnchors.SiteId));
assert(isequaln(anchors.LatitudeDeg,new.neighborhoodAnchors.LatitudeDeg(anchorOrder)) && ...
    isequaln(anchors.LongitudeDeg,new.neighborhoodAnchors.LongitudeDeg(anchorOrder)), ...
    "clpsPaper:Anchors","Anchor coordinates differ.");
for d=1:2
    s=studies{d}; loaded=load(s.masterDatabaseFile,"database"); db{d}=loaded.database;
    [dem{d},model{d}]=digitalElevationModel.loadTriaxialLunarDem(string(db{d}.meta.demSource));
    for p=1:3
        candidates=s.cases(cellfun(@(c) c.domain=="clps" && c.networkSize==3 && c.optimizer==solvers(p),s.cases));
        assert(numel(candidates)==1,"clpsPaper:Cases","Missing or duplicate %s %s CLPS case.",terrain(d),solvers(p));
        cases{d,p}=candidates{1};
        folder=fullfile(folders(d),cases{d,p}.name);
        selections{d,p}=readtable(fullfile(folder,"selected_network.csv"),"TextType","string");
        selected=selections{d,p};
        assert(height(selected)==3 && isequal(sort(selected.MasterCandidateId),sort(cases{d,p}.masterCandidateIds(:))), ...
            "clpsPaper:Selection","Saved selected network differs from checkpoint.");
        runs{d,p}=readtable(fullfile(folder,"independent_runs.csv"));
        assert(height(runs{d,p})==s.config.numberOfRuns && numel(unique(runs{d,p}.seed))==s.config.numberOfRuns, ...
            "clpsPaper:Runs","Incomplete independent-run table.");
    end
end
for field=["numberOfRuns","functionEvaluationBudget","populationSize","baseSeed","objectiveBackend"]
    assert(isequaln(old.config.(field),new.config.(field)),"clpsPaper:Protocol","Unmatched %s.",field);
end
assert(isequaln(db{1}.candidates.latitudesRad,db{2}.candidates.latitudesRad) && ...
    isequaln(db{1}.candidates.longitudesRad,db{2}.candidates.longitudesRad) && ...
    isequaln(db{1}.tracking,replaceChunkMetadata(db{2}.tracking,db{1}.tracking)) && ...
    isequaln(db{1}.prior,db{2}.prior) && isequaln(db{1}.ephemeris,db{2}.ephemeris) && ...
    isequaln(db{1}.measurement,db{2}.measurement) && isequaln(db{1}.config.visibility,db{2}.config.visibility) && ...
    isequaln(db{1}.config.terrain,db{2}.config.terrain), ...
    "clpsPaper:FrozenInputs","Candidate coordinates, tracking, prior or visibility settings differ.");
if ~isfolder(outputDirectory), mkdir(outputDirectory); end
if options.ClearGenerated, clearGeneratedAssets(outputDirectory); end
workbook=fullfile(outputDirectory,"clps_manuscript.xlsx");
style=publicationPlotStyle();
colors=[style.blueColor;style.orangeColor;style.greenColor];
budget=old.config.functionEvaluationBudget;
fe=unique([1;(old.config.populationSize:old.config.populationSize:budget).';budget]);
optimizerStats=table(); convergence=table(); performance=table();
for d=1:2
    for p=1:3
        r=sortrows(runs{d,p},"seed"); s=studies{d};
        assert(isequal(r.seed,(s.config.baseSeed+(0:s.config.numberOfRuns-1)).') && all(r.requestedFE==budget), ...
            "clpsPaper:Seeds","The expected paired seed cohort or FE budget is missing.");
        q=prctile(r.objective,[25 50 75]);
        optimizerStats=[optimizerStats;table(terrain(d),solvers(p),min(r.objective),q(2),q(1),q(3),q(3)-q(1), ...
            median(r.runtimeSeconds),min(r.comparisonFE),max(r.comparisonFE), ...
            'VariableNames',{'Terrain','Optimizer','Best','Median','Q1','Q3','IQR','MedianRuntimeS','MinFE','MaxFE'})]; %#ok<AGROW>
        history=nan(numel(fe),height(r));
        local=load(fullfile(folders(d),cases{d,p}.name,"domain_manifest.mat"),"database");
        local=local.database.candidates;
        locations=zeros(3*height(r),2);
        for j=1:height(r)
            file=fullfile(folders(d),cases{d,p}.name,sprintf("seed_%d",r.seed(j)),"checkpoint.mat");
            saved=load(file,"record"); record=saved.record;
            assert(record.seed==r.seed(j) && record.requestedFE==budget,"clpsPaper:History","History seed/budget mismatch.");
            ids=double(record.ids(:));
            if numel(ids)~=3 || any(ids<1 | ids>numel(local.latitudesRad) | ids~=fix(ids))
                error("clpsPaper:Locations","Invalid saved candidate IDs in %s.",file);
            end
            lat=local.latitudesRad(ids); lon=local.longitudesRad(ids);
            locations((j-1)*3+(1:3),:)=[rad2deg(lat(:)),mod(rad2deg(lon(:)),360)];
            f=record.history.fe(:); y=record.history.bestJ(:);
            assert(numel(f)==numel(y) && all(diff(f)>0) && ...
                abs(y(end)-r.objective(j))<=1e-8*max(1,abs(r.objective(j))),"clpsPaper:History","Invalid incumbent history.");
            for t=1:numel(fe)
                index=find(f<=fe(t),1,"last");
                if ~isempty(index) && fe(t)<=f(end) && isfinite(y(index)) && y(index)<db{d}.objective.infeasiblePenalty
                    history(t,j)=y(index);
                end
            end
        end
        runLocations{d,p}=locations;
        q=prctile(history,[25 50 75],2);
        convergence=[convergence;table(repmat(terrain(d),numel(fe),1),repmat(solvers(p),numel(fe),1),fe, ...
            q(:,1),q(:,2),q(:,3),sum(isfinite(history),2), ...
            'VariableNames',{'Terrain','Optimizer','FE','Q1','Median','Q3','FeasibleRuns'})]; %#ok<AGROW>
        c=cases{d,p};
        performance=[performance;table(terrain(d),solvers(p),c.objective,c.coverageScore, ...
            1000*c.meanRmsPositionErrorKm,1e6*c.meanRmsVelocityErrorKmS, ...
            1000*c.meanPositionThreeSigmaKm,1e6*c.meanVelocityThreeSigmaKmS, ...
            'VariableNames',{'Terrain','Optimizer','Objective','Coverage','PositionRMSE_m','VelocityRMSE_mmps', ...
            'Position3Sigma_m','Velocity3Sigma_mmps'})]; %#ok<AGROW>
    end
end
% One combined manuscript table and a workbook sheet retaining the full precision.
combined=join(optimizerStats,performance,"Keys",["Terrain","Optimizer"]);
writeSheet(workbook,"OptimizerPerformance",combined);
writeSheet(workbook,"Convergence",convergence);
writeLatex(outputDirectory,"optimizer_tracking_performance", ...
    ["Terrain","Solver","Best","Median","IQR","Coverage","\shortstack{Pos. RMSE\\(m)}","\shortstack{Vel. RMSE\\(mm/s)}"], ...
    [combined.Terrain,combined.Optimizer,fmt(combined.Best),fmt(combined.Median),fmt(combined.IQR), ...
    fmt(combined.Coverage),fmt(combined.PositionRMSE_m),fmt(combined.VelocityRMSE_mmps)],"llrrrrrr");
plotConvergence(convergence,terrain,solvers,colors,old.config.numberOfRuns,outputDirectory);
% Select the lowest-cost solver deterministically in each terrain (GA, PSO, ABC tie order).
best=zeros(1,2);
for d=1:2, [~,best(d)]=min(cellfun(@(c)c.objective,cases(d,:))); end
representative={selections{1,best(1)},selections{2,best(2)}};
% The saved matching, not nearest-center distance or row order, identifies
% each sensor's assigned site (including overlapping search disks).
network=representative{1};
assignment=network.AnchorAssignment(:);
if ~isequal(sort(assignment),(1:height(anchors)).')
    error("clpsPaper:Assignment","The original screening network must have one sensor assigned to each CLPS site.");
end
network.SiteId=string(anchors.SiteId(assignment));
network.SiteLabel=clpsSiteLabel(network.SiteId);
network=sortrows(network,"AnchorAssignment");
fprintf("Matched screening network: original %s; reference map network: %s.\n",solvers(best(1)),solvers(best(2)));
terrainStats=plotDem(dem,anchors,representative,terrain,outputDirectory);
writeSheet(workbook,"TerrainElevation",terrainStats);
writeLatex(outputDirectory,"terrain_elevation_statistics",["Site","Mean change (m)","RMS change (m)","Max. change (m)"], ...
    [terrainStats.SiteId,fmt(terrainStats.MeanDifferenceM),fmt(terrainStats.RmsDifferenceM),fmt(terrainStats.MaxAbsDifferenceM)],"lrrr");
writeSheet(workbook,"Anchors",anchors);
demMetadata=table(terrain(:),[string(model{1}.sourceFile);string(model{2}.sourceFile)], ...
    [model{1}.rawRasterSize(1);model{2}.rawRasterSize(1)], ...
    [model{1}.rawRasterSize(2);model{2}.rawRasterSize(2)], ...
    [model{1}.latitudeSpacingDeg;model{2}.latitudeSpacingDeg], ...
    [model{1}.longitudeSpacingDeg;model{2}.longitudeSpacingDeg], ...
    [string(model{1}.workflowRepresentation);string(model{2}.workflowRepresentation)], ...
    'VariableNames',{'Terrain','SourceFile','Rows','Columns','LatitudeStepDeg','LongitudeStepDeg','WorkflowRepresentation'});
writeSheet(workbook,"DEMMetadata",demMetadata);
writeLatex(outputDirectory,"clps_anchors",["Site","Latitude (deg)","East longitude (deg)","Radius (km)"], ...
    [string(anchors.SiteId),fmt(anchors.LatitudeDeg),fmt(anchors.LongitudeDeg),repmat("100",3,1)],"lrrr");
c=db{1}.config; abcLimit=20; if isfield(old.config,"abcLimit"), abcLimit=old.config.abcLimit; end
protocol=["Network size","3";"Search radius (km)","100";"Candidate spacing (km)",string(c.candidates.spacingKm); ...
    "RSOs",string(db{1}.meta.numberOfObjects);"Epochs",string(numel(db{1}.tracking.times)); ...
    "Epoch interval (s)",string(median(diff(db{1}.tracking.times))); ...
    "Horizon range (km)",string(c.terrain.maximumRangeKm);"Horizon radial step (km)",string(c.terrain.rangeStepKm); ...
    "Horizon azimuth step (deg)",string(rad2deg(c.terrain.horizonAzimuthStepRad)); ...
    "Population / swarm / colony",string(old.config.populationSize);"ABC abandonment limit",string(abcLimit); ...
    "Requested FE per run",string(budget);"Runs per solver",string(old.config.numberOfRuns); ...
    "First seed",string(old.config.baseSeed);"Objective backend",string(old.config.objectiveBackend); ...
    "Synthetic lat. grid step (deg)",string(model{1}.latitudeSpacingDeg); ...
    "Reference lat. grid step (deg)",string(model{2}.latitudeSpacingDeg)];
writeLatex(outputDirectory,"study_protocol",["Parameter","Value"],protocol,"lr");
writeSheet(workbook,"StudyProtocol",array2table(protocol,'VariableNames',{'Parameter','Value'}));
[screening,horizons]=matchedScreening(db,dem,network,terrain,outputDirectory,workbook);
writeSheet(workbook,"RSOScreening",screening);
writeSheet(workbook,"HorizonProfiles",horizons);
horizonSummary=table();
for j=1:height(network)
    candidate=network.MasterCandidateId(j);
    a=horizons(horizons.MasterCandidateId==candidate & horizons.Terrain=="Synthetic",:);
    b=horizons(horizons.MasterCandidateId==candidate & horizons.Terrain=="Reference",:);
    assert(isequal(a.AzimuthDeg,b.AzimuthDeg),"clpsPaper:Horizon","Horizon grid mismatch.");
    dz=b.HorizonDeg-a.HorizonDeg;
    horizonSummary=[horizonSummary;table(network.SiteId(j),network.SiteLabel(j),candidate,mean(dz),sqrt(mean(dz.^2)),max(abs(dz)), ...
        'VariableNames', {'SiteId','SiteLabel','MasterCandidateId','MeanChangeDeg','RmsChangeDeg','MaxAbsChangeDeg'})]; %#ok<AGROW>
end
writeSheet(workbook,"HorizonStatistics",horizonSummary);
writeLatex(outputDirectory,"horizon_statistics",["CLPS site","Mean (deg)","RMS (deg)","Max. abs. (deg)"], ...
    [horizonSummary.SiteLabel,fmt(horizonSummary.MeanChangeDeg),fmt(horizonSummary.RmsChangeDeg), ...
    fmt(horizonSummary.MaxAbsChangeDeg)],"lrrr");
% Evaluate the selected networks crosswise on both frozen master databases.
cross=table(); placement=table();
for p=1:3
    ids={selections{1,p}.MasterCandidateId,selections{2,p}.MasterCandidateId};
    scores=zeros(2);
    for selectedTerrain=1:2
        for evaluateTerrain=1:2
            [scores(selectedTerrain,evaluateTerrain),details]=optimization.networkObjective(ids{selectedTerrain},db{evaluateTerrain},"information");
            assert(details.feasible,"clpsPaper:CrossScore","Cross-scored network is infeasible.");
        end
        assert(abs(scores(selectedTerrain,selectedTerrain)-cases{selectedTerrain,p}.objective)<= ...
            1e-8*max(1,abs(cases{selectedTerrain,p}.objective)),"clpsPaper:CrossScore","Stored objective mismatch.");
    end
    a=selections{1,p}; b=selections{2,p};
    oldSite=string(old.neighborhoodAnchors.SiteId(a.AnchorAssignment));
    newSite=string(new.neighborhoodAnchors.SiteId(b.AnchorAssignment));
    [found,idx]=ismember(oldSite,newSite); assert(all(found) && numel(unique(idx))==3,"clpsPaper:Assignment","Anchor assignment mismatch.");
    b=b(idx,:);
    h=sin(deg2rad(b.LatitudeDeg-a.LatitudeDeg)/2).^2+cosd(a.LatitudeDeg).*cosd(b.LatitudeDeg).* ...
        sin(deg2rad(b.LongitudeDeg-a.LongitudeDeg)/2).^2;
    shift=2*c.moon.radiusKm*asin(sqrt(min(1,max(0,h))));
    cross=[cross;table(solvers(p),scores(1,1),scores(1,2),scores(2,1),scores(2,2),scores(1,2)-scores(2,2), ...
        mean(shift),max(shift),nnz(a.MasterCandidateId==b.MasterCandidateId), ...
        'VariableNames',{'Optimizer','SyntheticOnSynthetic','SyntheticOnReference','ReferenceOnSynthetic','ReferenceOnReference', ...
        'ReferenceCostImprovement','MeanShiftKm','MaxShiftKm','UnchangedSites'})]; %#ok<AGROW>
    placement=[placement;table(repmat(solvers(p),3,1),oldSite,a.MasterCandidateId,b.MasterCandidateId, ...
        a.LatitudeDeg,a.LongitudeDeg,b.LatitudeDeg,b.LongitudeDeg,shift, ...
        'VariableNames',{'Optimizer','SiteId','OriginalId','RevisedId','OriginalLat','OriginalLon','RevisedLat','RevisedLon','ShiftKm'})]; %#ok<AGROW>
end
% Cross-evaluation remains an in-memory diagnostic, not a manuscript table.
plotLocations(dem{1},runLocations,selections,solvers,terrain,anchors,outputDirectory);
report=struct("outputDirectory",outputDirectory,"optimizerStatistics",optimizerStats,"crossScores",cross, ...
    "terrainStatistics",terrainStats,"screening",screening,"placement",placement, ...
    "screeningNetwork",network,"horizonProfiles",horizons,"horizonStatistics",horizonSummary, ...
    "combinedPerformance",combined,"workbook",workbook);
disp(combined(:,["Terrain","Optimizer","Best","Median","IQR","Coverage","PositionRMSE_m","VelocityRMSE_mmps"]));
fprintf("Manuscript assets written to %s.\n",outputDirectory);
end

function tracking=replaceChunkMetadata(tracking,reference)
% The revision changes only paths to candidate chunks, not propagation.
tracking.measurementJacobianChunks=reference.measurementJacobianChunks;
end

function plotConvergence(data,terrain,solvers,colors,numberOfRuns,out)
fig=paperFigure(7.0,3.5); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,1,2,"TileSpacing","loose","Padding","loose");
complete=data.FeasibleRuns==numberOfRuns & isfinite(data.Q1) & isfinite(data.Q3);
assert(any(complete),"clpsPaper:Convergence","No common feasible FE checkpoints.");
limits=[min(data.Q1(complete)) max(data.Q3(complete))];
if diff(limits)==0, limits=limits+[-.01 .01]; end
for d=1:2
    ax=nexttile(layout); hold(ax,"on"); handles=gobjects(3,1);
    for p=1:3
        r=data(data.Terrain==terrain(d) & data.Optimizer==solvers(p),:);
        % Shaded IQR only where the entire paired cohort has a feasible incumbent.
        good=r.FeasibleRuns==numberOfRuns & isfinite(r.Q1) & isfinite(r.Q3);
        % Keep gaps explicit: do not bridge unobserved FE intervals.
        q1=r.Q1; q3=r.Q3; med=r.Median; q1(~good)=NaN; q3(~good)=NaN; med(~good)=NaN;
        starts=find(diff([false;good;false])==1); stops=find(diff([false;good;false])==-1)-1;
        for segment=1:numel(starts)
            i=starts(segment):stops(segment);
            fill(ax,[r.FE(i);flipud(r.FE(i))],[q1(i);flipud(q3(i))], ...
                0.86+0.14*colors(p,:),"EdgeColor","none","HandleVisibility","off");
        end
        handles(p)=plot(ax,r.FE,med,"Color",colors(p,:),"LineWidth",1.25,"LineStyle",lineStyle(p));
    end
    uistack(handles,"top");
    title(ax,terrain(d)+" DEM","FontWeight","normal");
    ylim(ax,limits+0.025*diff(limits)*[-1 1]);
    styleAxes(ax);
end
xlabel(layout,"Function evaluations"); ylabel(layout,"Median negative information gain");
lg=legend(handles,solvers+" (IQR shaded)","Orientation","horizontal","Box","off"); lg.Layout.Tile="south";
exportPaper(fig,out,"optimizer_convergence");
end

function T=plotDem(dem,anchors,selected,terrain,out)
fig=paperFigure(7.0,8.8); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,3,2,"TileSpacing","loose","Padding","loose");
x=-100:0.25:100; [X,Y]=meshgrid(x); inside=hypot(X,Y)<=100;
T=table(); handles=gobjects(4,1);
for k=1:height(anchors)
    lat0=deg2rad(anchors.LatitudeDeg(k)); lon0=deg2rad(anchors.LongitudeDeg(k));
    delta=hypot(X(inside),Y(inside))/1737.4; bearing=atan2(X(inside),Y(inside));
    lat=asin(min(1,max(-1,sin(lat0).*cos(delta)+cos(lat0).*sin(delta).*cos(bearing))));
    lon=mod(lon0+atan2(sin(bearing).*sin(delta).*cos(lat0),cos(delta)-sin(lat0).*sin(lat)),2*pi);
    z={dem{1}(lat(:),lon(:)),dem{2}(lat(:),lon(:))};
    assert(all(isfinite([z{1};z{2}])),"clpsPaper:DEM","Incomplete DEM coverage.");
    dz=1000*(z{2}-z{1}); limits=[min([z{1};z{2}]) max([z{1};z{2}])];
    if diff(limits)==0, limits=limits+[-.001 .001]; end
    T=[T;table(string(anchors.SiteId(k)),mean(dz),sqrt(mean(dz.^2)),std(dz,1),max(abs(dz)), ...
        'VariableNames',{'SiteId','MeanDifferenceM','RmsDifferenceM','StdDifferenceM','MaxAbsDifferenceM'})]; %#ok<AGROW>
    for d=1:2
        ax=nexttile(layout); img=nan(size(X)); img(inside)=z{d};
        imagesc(ax,x,x,img,"AlphaData",inside); set(ax,"YDir","normal"); axis(ax,"image");
        hold(ax,"on"); theta=linspace(0,2*pi,361); handles(1)=plot(ax,100*cos(theta),100*sin(theta),"k--","LineWidth",.65);
        handles(2)=plot(ax,0,0,"k+","MarkerSize",6,"LineWidth",1);
        for j=1:2
            s=selected{j}; [east,north]=projectLocal(deg2rad(s.LatitudeDeg),deg2rad(s.LongitudeDeg),lat0,lon0);
            within=hypot(east,north)<=100+1e-6; marker="o"; if j==2, marker="^"; end
            handles(j+2)=plot(ax,east(within),north(within),marker,"MarkerSize",5,"MarkerEdgeColor","k","MarkerFaceColor","w","LineStyle","none");
        end
        colormap(ax,parula(256)); clim(ax,limits); cb=colorbar(ax); cb.Label.String="Elevation (km)";
        title(ax,clpsSiteLabel(string(anchors.SiteId(k)))+" | "+terrain(d),"FontWeight","normal","Interpreter","none");
        styleAxes(ax);
    end
end
xlabel(layout,"East (km)"); ylabel(layout,"North (km)");
lg=legend(handles,["100 km boundary","CLPS anchor","Synthetic best","Reference best"], ...
    "NumColumns",2,"Box","off"); lg.Layout.Tile="south";
exportPaper(fig,out,"dem_comparison");
end

function [east,north]=projectLocal(lat,lon,lat0,lon0)
dlon=lon-lon0;
a=sin((lat-lat0)/2).^2+cos(lat).*cos(lat0).*sin(dlon/2).^2;
radius=2*1737.4*asin(sqrt(min(1,max(0,a))));
bearing=atan2(sin(dlon).*cos(lat),cos(lat0).*sin(lat)-sin(lat0).*cos(lat).*cos(dlon));
east=radius.*sin(bearing); north=radius.*cos(bearing);
end

function [T,H]=matchedScreening(db,dem,network,terrain,out,workbook)
ids=network.MasterCandidateId(:); n=numel(ids); T=table(); H=table();
counts=cell(1,2); accepted=cell(1,2); horizon=cell(1,2);
categories=["Below elevation mask","Terrain","Earth only","Sun only","Earth and Sun","Accepted"];
for d=1:2
    m=db{d}; c=m.config; times=m.tracking.times(:);
    [earth,sun]=optimization.selectEphemerides(m,times);
    horizon{d}=optimization.loadChunkedCandidateData(m,ids,"maximumTerrainElevationRad");
    az=m.terrain.horizonAzimuthsRad;
    [accepted{d},g]=optimization.buildFilteredVisibilityDatabase(times,m.tracking.referenceStateHistories, ...
        m.candidates.latitudesRad(ids),m.candidates.longitudesRad(ids),dem{d},az,horizon{d},earth,sun, ...
        c.visibility.minimumElevationRad,c.terrain.horizonMarginRad,c.visibility.earthRadiusKm,c.visibility.sunRadiusKm, ...
        c.visibility.sunMinimumAngularSeparationRad,c.moon.radiusKm,c.moon.theta0Rad, ...
        2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
    assert(isequal(accepted{d},optimization.loadChunkedCandidateData(m,ids,"filteredAvailability")), ...
        "clpsPaper:Screening","Recomputed screening does not reproduce cached availability.");
    masks={~g.geometricAvailability,g.geometricAvailability & ~g.terrainAvailability, ...
        g.terrainAvailability & g.earthBlocked & ~g.sunBlocked,g.terrainAvailability & ~g.earthBlocked & g.sunBlocked, ...
        g.terrainAvailability & g.earthBlocked & g.sunBlocked,g.accepted};
    no=m.meta.numberOfObjects; counts{d}=zeros(no,6);
    for j=1:6, counts{d}(:,j)=reshape(sum(masks{j},[1 2]),no,1); end
    assert(all(sum(counts{d},2)==n*numel(times)),"clpsPaper:Accounting","Screening categories do not partition opportunities.");
    for j=1:n
        H=[H;table(repmat(terrain(d),numel(az),1),repmat(network.SiteId(j),numel(az),1), ...
            repmat(network.SiteLabel(j),numel(az),1),repmat(ids(j),numel(az),1),rad2deg(az(:)),rad2deg(horizon{d}(j,:).'), ...
            'VariableNames',{'Terrain','SiteId','SiteLabel','MasterCandidateId','AzimuthDeg','HorizonDeg'})]; %#ok<AGROW>
    end
end
total=n*numel(db{1}.tracking.times); rso=(1:no).';
names="RSO "+string(rso);
if isfield(db{1},"rso") && ismember("Name",string(db{1}.rso.catalog.Properties.VariableNames))
    names=string(db{1}.rso.catalog.Name);
end
for d=1:2
    for j=1:6
        T=[T;table(repmat(terrain(d),no,1),rso,names,repmat(categories(j),no,1),counts{d}(:,j),100*counts{d}(:,j)/total, ...
            'VariableNames',{'Terrain','RSO','Name','Category','Count','Percent'})]; %#ok<AGROW>
    end
end
gain=reshape(sum(~accepted{1} & accepted{2},[1 2]),no,1);
loss=reshape(sum(accepted{1} & ~accepted{2},[1 2]),no,1);
changes=table(rso,names,100*counts{1}(:,6)/total,100*counts{2}(:,6)/total,100*(gain-loss)/total,gain,loss, ...
    'VariableNames',{'RSO','Name','SyntheticPercent','ReferencePercent','DeltaPercentagePoints','Gained','Lost'});
writeSheet(workbook,"RSOAcceptedChanges",changes);
writeLatex(out,"rso_accepted_changes",["RSO","Synthetic (\%)","Reference (\%)","Change (pp)","Gained","Lost"], ...
    [string(rso),fmt(changes.SyntheticPercent),fmt(changes.ReferencePercent),fmt(changes.DeltaPercentagePoints),string(gain),string(loss)],"rrrrrr");
fig=paperFigure(7.0,5.0); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,2,1,"TileSpacing","loose","Padding","loose");
palette=[.72 .72 .72;.55 .37 .23;.16 .40 .70;.92 .58 .14;.55 .28 .61;.15 .58 .38];
for d=1:2
    ax=nexttile(layout); bars=bar(ax,rso,100*counts{d}/total,"stacked","BarWidth",.84);
    for j=1:6, bars(j).FaceColor=palette(j,:); bars(j).EdgeColor="none"; end
    ylim(ax,[0 100]); xlim(ax,[.5 no+.5]); xticks(ax,rso);
    title(ax,terrain(d),"FontWeight","normal"); styleAxes(ax);
end
xlabel(layout,"RSO index"); ylabel(layout,"Opportunities (%)"); lg=legend(bars,categories,"Orientation","horizontal","NumColumns",3,"Box","off");
lg.Layout.Tile="south";
exportPaper(fig,out,"rso_measurement_screening");
clear cleanup
fig=paperFigure(7.0,5.8); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,3,1,"TileSpacing","loose","Padding","loose");
for j=1:n
    ax=nexttile(layout); hold(ax,"on");
    a=plot(ax,rad2deg(az),rad2deg(horizon{1}(j,:)),"Color",[.1 .35 .62],"LineWidth",1.0);
    b=plot(ax,rad2deg(az),rad2deg(horizon{2}(j,:)),"--","Color",[.82 .32 .08],"LineWidth",1.0);
    xlim(ax,[0 360]); xticks(ax,0:60:360); title(ax,network.SiteLabel(j)+" search region","FontWeight","normal","Interpreter","none");
    styleAxes(ax);
end
xlabel(layout,"Azimuth (deg)"); ylabel(layout,"Terrain horizon elevation (deg)"); lg=legend([a b],terrain+" DEM","Orientation","horizontal","Box","off"); lg.Layout.Tile="south";
exportPaper(fig,out,"horizon_profiles");
end

function fig=paperFigure(w,h)
fig=figure("Visible","off","Color","w","Units","inches","Position",[.5 .5 w h]);
end
function styleAxes(ax)
style=publicationPlotStyle();
set(ax,"FontName",style.fontName,"FontSize",9,"LineWidth",.65,"TickDir","out","Box","on","Layer","top");
end
function exportPaper(fig,out,name)
set(findall(fig,"-property","FontName"),"FontName","Arial");
drawnow;
setappdata(fig,"ManuscriptTypographyFinalized",true);
fig.Units="inches"; dimensions=fig.Position(3:4);
exportManuscriptFigure(fig,fullfile(out,name+".eps"),dimensions(1),dimensions(2));
end

function writeSheet(workbook,sheet,T)
writetable(T,workbook,"Sheet",sheet,"WriteMode","overwritesheet");
end

function clearGeneratedAssets(out)
% Delete only files owned by this postprocessor (including its legacy exports).
% Never recursively delete a supplied directory or any study/database files.
stems=["dem_comparison","rso_measurement_screening","optimizer_convergence","horizon_profiles", ...
    "observer_location_comparison","clps_manuscript","optimizer_tracking_performance", ...
    "optimizer_statistics","tracking_performance","terrain_elevation_statistics","clps_anchors", ...
    "dem_metadata","study_protocol","horizon_statistics","rso_accepted_changes", ...
    "selected_network_cross_scores","selected_network_placement"];
for stem=stems
    for extension=[".csv",".xlsx",".tex",".eps",".pdf",".png"]
        file=fullfile(out,stem+extension);
        if isfile(file), delete(file); end
    end
end
end

function plotLocations(dem,runLocations,selections,solvers,terrain,anchors,out)
% Common grayscale polar backdrop for both terrain cases. Mark all saved
% run locations lightly, and the best network in each terrain prominently.
style=publicationPlotStyle(); style.axisFontSize=8;
fig=paperFigure(7.0,9.2); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,3,2,"TileSpacing","loose","Padding","loose");
colors=[.09 .36 .68;.79 .28 .12]; pale=.65+.35*colors;
markers=["o","^"]; anchorMarkers=["+","x","d"]; handles=gobjects(4+height(anchors),1);
for p=1:3
    for h=1:2
        north=h==2; hemisphere="south"; edges=-90:10:0;
        if north, hemisphere="north"; edges=0:10:90; end
        ax=nexttile(layout); hold(ax,"on");
        plotPolarSelectionMap(ax,zeros(9,12),edges,0:30:360,dem,style,hemisphere);
        % The latitude ring labels can obscure selected sites. Keep rings,
        % but place only longitude labels outside the lunar disk.
        labels=findall(ax,"Type","text");
        for label=labels.'
            if endsWith(string(label.String),["N","S"]), delete(label); end
        end
        xlim(ax,[-1.24 1.24]); ylim(ax,[-1.24 1.24]);
        for d=1:2
            [x,y]=projectPolar(runLocations{d,p},north);
            handles(d)=scatter3(ax,x,y,4*ones(size(x)),9,pale(d,:),markers(d), ...
                "filled","MarkerEdgeColor","none");
        end
        for d=1:2
            selection=selections{d,p};
            [x,y]=projectPolar([selection.LatitudeDeg selection.LongitudeDeg],north);
            % Different sizes/open symbols reveal coincident best locations.
            markerSize=55; if d==1, markerSize=85; end
            handles(d+2)=scatter3(ax,x,y,(5+d)*ones(size(x)),markerSize,colors(d,:),markers(d), ...
                "MarkerFaceColor","none","LineWidth",1.4);
        end
        % Each anchor has a distinct symbol keyed to its actual site name.
        % Keep the legend outside the maps, away from selected locations.
        for k=1:height(anchors)
            [x,y]=projectPolar([anchors.LatitudeDeg(k) anchors.LongitudeDeg(k)],north);
            handles(4+k)=scatter3(ax,x,y,8*ones(size(x)),35,"k",anchorMarkers(k),"LineWidth",1.1);
        end
        title(ax,solvers(p)+" | "+hemisphere, ...
            "FontSize",10,"FontWeight","normal");
    end
end
lg=legend(handles,["Synthetic runs","Reference runs","Synthetic best","Reference best", ...
    clpsSiteLabel(string(anchors.SiteId)).'+" anchor"], ...
    "Orientation","horizontal","NumColumns",2,"FontSize",9,"Box","off");
lg.Layout.Tile="south";
exportPaper(fig,out,"observer_location_comparison");
end

function labels=clpsSiteLabel(ids)
labels=string(ids);
labels=replace(labels,"BGM","Blue Ghost ");
labels(labels=="IM3")="IM-3";
labels(labels=="POLE_MOUTON")="Mons Mouton proxy";
labels(labels=="POLE_SCHRODINGER")="Schrodinger Basin proxy";
end

function [x,y]=projectPolar(locations,north)
keep=(locations(:,1)>=0)==north;
radius=(90-abs(locations(keep,1)))/90;
x=radius.*sind(locations(keep,2)); y=radius.*cosd(locations(keep,2));
end
function s=lineStyle(i)
styles=["-","--",":"]; s=styles(i);
end
function s=fmt(x)
s=compose("%.5g",x);
end
function writeLatex(out,name,headers,rows,alignment)
% Caption and label belong in the manuscript. Fragments require booktabs.
fid=fopen(fullfile(out,name+".tex"),"w"); assert(fid>=0,"clpsPaper:File","Cannot write LaTeX table.");
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,"%s\n%s\n",string(char(92))+"begin{tabular}{"+alignment+"}",string(char(92))+"toprule");
rowEnd=string(char([92 92]));
fprintf(fid,"%s %s\n%s\n",join(headers," & "),rowEnd,string(char(92))+"midrule");
for k=1:size(rows,1)
    cells=replace(rows(k,:),"&",string(char(92))+"&"); cells=replace(cells,"_",string(char(92))+"_");
    fprintf(fid,"%s %s\n",join(cells," & "),rowEnd);
end
fprintf(fid,"%s\n%s\n",string(char(92))+"bottomrule",string(char(92))+"end{tabular}");
end
