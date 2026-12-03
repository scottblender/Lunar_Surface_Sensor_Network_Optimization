function [report,fig]=compareGlobalDemElevations(syntheticFile,fullFile,options)
% COMPAREGLOBALDEMELEVATIONS Compare the two workflow-compatible DEMs globally.
% Difference = full minus synthetic, in km. The low-degree trend is a
% descriptive diagnostic, not a correction or proof of a vertical datum.
arguments
    syntheticFile (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    fullFile (1,1) string = "data/Full_Resolution_DEM.mat"
    options.RevisedFile (1,1) string = ""
    options.GridStepDeg (1,1) double {mustBePositive,mustBeFinite} = 0.125
    options.ChangeThresholdM (1,1) double {mustBeNonnegative,mustBeFinite} = 100
    options.Visible (1,1) string {mustBeMember(options.Visible,["on","off"])} = "on"
    options.OutputDirectory (1,1) string = ""
end
[synthetic,a]=digitalElevationModel.loadTriaxialLunarDem(syntheticFile);
[full,b]=digitalElevationModel.loadTriaxialLunarDem(fullFile);
nLat=max(6,ceil(180/options.GridStepDeg)); nLon=2*nLat;
if nLat*nLon>5e7
    error("globalDem:GridSize","Choose a larger comparison grid step to limit memory.");
end
step=180/nLat;
latitude=-90+step/2+(0:nLat-1).'*step;
longitude=step/2+(0:nLon-1)*step;
z0=sampleDem(synthetic,latitude,longitude);
z1=sampleDem(full,latitude,longitude);
three=options.RevisedFile~="";
if three
    [revised,c]=digitalElevationModel.loadTriaxialLunarDem(options.RevisedFile);
    z2=sampleDem(revised,latitude,longitude);
end
delta=z1-z0;
% Uniform longitude/latitude samples are not equal-area. Weight by cos(lat)
% for global statistics and for the low-degree least-squares fit.
weight=cosd(latitude); totalWeight=nLon*sum(weight);
weightedMean=@(v)sum(v.*weight,"all")/totalWeight;
meanDelta=weightedMean(delta);
rmsDelta=sqrt(weightedMean(delta.^2));
stdDelta=sqrt(weightedMean((delta-meanDelta).^2));
% Fit a real degree-zero/one/two spherical basis on a bounded subsample.
stride=max(1,ceil(sqrt(nLat*nLon/100000)));
[la,lo]=ndgrid(deg2rad(latitude(1:stride:end)),deg2rad(longitude(1:stride:end)));
A=trendBasis(la(:),lo(:));
w=sqrt(cos(la(:)));
sample=delta(1:stride:end,1:stride:end);
coeff=(A.*w)\(sample(:).*w);
residual=zeros(size(delta));
for first=1:64:nLat
    rows=first:min(first+63,nLat);
    [la,lo]=ndgrid(deg2rad(latitude(rows)),deg2rad(longitude));
    trend=reshape(trendBasis(la(:),lo(:))*coeff,numel(rows),nLon);
    residual(rows,:)=delta(rows,:)-trend;
end
residualRms=sqrt(weightedMean(residual.^2));
if stdDelta>0
    explained=100*(1-weightedMean(residual.^2)/stdDelta^2);
else
    explained=NaN; % Constant difference has no spatial variance to explain.
end
metadata=table(["Synthetic";"Full"],[string(a.sourceClass);string(b.sourceClass)], ...
    [a.rawRasterSize(1);b.rawRasterSize(1)],[a.rawRasterSize(2);b.rawRasterSize(2)], ...
    [a.latitudeSpacingDeg;b.latitudeSpacingDeg],[a.longitudeSpacingDeg;b.longitudeSpacingDeg], ...
    [string(a.workflowRepresentation);string(b.workflowRepresentation)], ...
    'VariableNames',{'DEM','SourceClass','Rows','Columns','LatitudeStepDeg','LongitudeStepDeg','WorkflowRepresentation'});
if three
    extra=table("Revised",string(c.sourceClass),c.rawRasterSize(1),c.rawRasterSize(2), ...
        c.latitudeSpacingDeg,c.longitudeSpacingDeg,string(c.workflowRepresentation), ...
        'VariableNames',metadata.Properties.VariableNames);
    metadata=[metadata(1,:);extra;metadata(2,:)];
end
summary=table(nLat*nLon,step,1000*meanDelta,1000*rmsDelta,1000*stdDelta, ...
    1000*min(delta,[],"all"),1000*max(delta,[],"all"), ...
    1000*max(abs(delta),[],"all"),100*weightedMean(abs(delta)>options.ChangeThresholdM/1000), ...
    1000*residualRms,explained, ...
    'VariableNames',{'SampleCount','ComparisonStepDeg','MeanDifferenceM','RmsDifferenceM','StdDifferenceM', ...
    'MinimumDifferenceM','MaximumDifferenceM','MaxAbsDifferenceM','AreaAboveThresholdPercent', ...
    'DetrendedRmsM','LowDegreeExplainedPercent'});
trend=table(["Constant";"X";"Y";"Z";"X2-Y2";"3Z2-1";"XY";"XZ";"YZ"],1000*coeff, ...
    'VariableNames',{'Basis','CoefficientM'});
report=struct("metadata",metadata,"summary",summary,"trend",trend, ...
    "changeThresholdM",options.ChangeThresholdM,"syntheticFile",syntheticFile,"fullFile",fullFile);
if three
    differences={z2-z0,z1-z0,z1-z2};
    means=cellfun(@(v)1000*weightedMean(v),differences).';
    rms=cellfun(@(v)1000*sqrt(weightedMean(v.^2)),differences).';
    report.pairwise=table(["Revised minus synthetic";"Full minus synthetic";"Full minus revised"],means,rms, ...
        'VariableNames',{'Comparison','MeanDifferenceM','RmsDifferenceM'});
    disp(report.pairwise);
end
disp(metadata); disp(summary);
fprintf("Difference convention: full minus synthetic; global statistics are area weighted.\n");
fprintf("Low-degree removal is diagnostic only; no DEM file has been modified.\n");

fig=figure("Name","Global synthetic vs full DEM","NumberTitle","off","Visible",options.Visible, ...
    "WindowStyle","normal","Color","w","Units","inches","Position",[.5 .5 10 7]);
if three
    fig.Position=[.5 .5 13 4.5];
    layout=tiledlayout(fig,1,3,"TileSpacing","loose","Padding","loose");
else
    layout=tiledlayout(fig,2,2,"TileSpacing","loose","Padding","loose");
end
% Limit image display size; the statistics above use all comparison samples.
displayStride=max(1,ceil(nLon/1440));
rows=1:displayStride:nLat; columns=1:displayStride:nLon;
limits=[min([min(z0,[],"all"),min(z1,[],"all")]) max([max(z0,[],"all"),max(z1,[],"all")])];
if diff(limits)==0, limits=limits+[-.001 .001]; end
t=linspace(0,1,129).'; blue=[.12 .32 .72]; red=[.72 .15 .13];
diverging=[blue+(1-blue).*t;1+(red-1).*t(2:end)];
data={z0,z1,delta,residual};
titles=["Synthetic DEM","Full-resolution DEM","Full minus synthetic","Difference after low-degree trend removal"];
if three
    data={z0,z2,z1}; titles=["Original synthetic","Globally revised synthetic","Full-resolution DEM"];
    limits=[min(limits(1),min(z2,[],"all")) max(limits(2),max(z2,[],"all"))];
    if diff(limits)==0, limits=limits+[-.001 .001]; end
end
for k=1:numel(data)
    ax=nexttile(layout);
    imagesc(ax,longitude(columns),latitude(rows),data{k}(rows,columns));
    set(ax,"YDir","normal","FontSize",10,"TickDir","out");
    xlim(ax,[0 360]); ylim(ax,[-90 90]); xticks(ax,0:90:360); yticks(ax,-90:45:90);
    pbaspect(ax,[2 1 1]); title(ax,titles(k),"FontWeight","normal");
    if ~three
        cb=colorbar(ax,"southoutside"); cb.Label.String="Elevation (km)";
    end
    if three || k<=2
        colormap(ax,parula(256)); clim(ax,limits);
    else
        m=max(abs(data{k}),[],"all"); if m<1e-12, m=.001; end
        colormap(ax,diverging); clim(ax,[-m m]); cb.Label.String="Difference (km)";
    end
end
if three
    cb=colorbar(ax); cb.Layout.Tile="east"; cb.Label.String="Elevation (km)";
end
xlabel(layout,"East longitude (deg)"); ylabel(layout,"Latitude (deg)");
drawnow;
if options.OutputDirectory~=""
    out=options.OutputDirectory; if ~isfolder(out), mkdir(out); end
    file=fullfile(out,"global_dem_comparison.xlsx");
    writetable(metadata,file,"Sheet","DEMMetadata","WriteMode","overwritesheet");
    writetable(summary,file,"Sheet","GlobalStatistics","WriteMode","overwritesheet");
    writetable(trend,file,"Sheet","LowDegreeTrend","WriteMode","overwritesheet");
    setappdata(fig,"ManuscriptTypographyFinalized",true);
    if three
        writetable(report.pairwise,file,"Sheet","PairwiseStatistics","WriteMode","overwritesheet");
        exportManuscriptFigure(fig,fullfile(out,"global_three_dem_comparison.eps"),13,4.5);
    else
        exportManuscriptFigure(fig,fullfile(out,"global_dem_comparison.eps"),10,7);
    end
end
if options.Visible=="on", fig.WindowState="maximized"; end
end

function z=sampleDem(dem,latitude,longitude)
% Evaluate matched geographic coordinates in bounded blocks, not raw array order.
z=zeros(numel(latitude),numel(longitude));
for first=1:64:numel(latitude)
    rows=first:min(first+63,numel(latitude));
    [lat,lon]=ndgrid(deg2rad(latitude(rows)),deg2rad(longitude));
    z(rows,:)=reshape(dem(lat(:),lon(:)),numel(rows),numel(longitude));
end
if ~all(isfinite(z),"all")
    error("globalDem:Coverage","Every DEM must cover the sampled global grid.");
end
end

function A=trendBasis(lat,lon)
x=cos(lat).*cos(lon); y=cos(lat).*sin(lon); z=sin(lat);
A=[ones(size(x)),x,y,z,x.^2-y.^2,3*z.^2-1,x.*y,x.*z,y.*z];
end
