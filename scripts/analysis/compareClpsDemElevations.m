function [report,figures] = compareClpsDemElevations(originalFile,revisedFile,anchorsFile,options)
% COMPARECLPSDEMELEVATIONS - Compare registered DEM elevations in the original 100-km disks.
% Elevation differences are revised minus original (meters); equal grid spacing
% does not imply equal elevations. The common plotting grid is not native DEM resolution.
arguments
    originalFile (1,1) string = "data/Synthetic_Lunar_DEM.mat"
    revisedFile (1,1) string = "data/Synthetic_Lunar_DEM_CLPS_Revised.mat"
    anchorsFile (1,1) string = "results/paper_study_global_25_100_no_surrogate/clps_neighborhood_anchors.csv"
    options.SpacingKm (1,1) double {mustBePositive,mustBeFinite} = 0.25
    options.ToleranceM (1,1) double {mustBeNonnegative,mustBeFinite} = 1e-6
    options.Visible (1,1) string {mustBeMember(options.Visible,["on","off"])} = "on"
    options.OutputDirectory (1,1) string = ""
end
anchors=readtable(anchorsFile,"TextType","string");
assert(height(anchors)==3 && numel(unique(anchors.SiteId))==3, ...
    "clpsDem:Anchors","Supply the original three selected CLPS anchors.");
[original,oldModel]=digitalElevationModel.loadTriaxialLunarDem(originalFile);
[revised,newModel]=digitalElevationModel.loadTriaxialLunarDem(revisedFile);
fprintf("Original grid [rows columns]: %d x %d | angular spacing %.9g x %.9g deg\n", ...
    oldModel.rawRasterSize,oldModel.latitudeSpacingDeg,oldModel.longitudeSpacingDeg);
fprintf("Revised grid  [rows columns]: %d x %d | angular spacing %.9g x %.9g deg\n", ...
    newModel.rawRasterSize,newModel.latitudeSpacingDeg,newModel.longitudeSpacingDeg);

radius=100; moonRadius=1737.4;
% An odd-sized plotting grid retains the exact anchor at x=y=0.
n=ceil(radius/options.SpacingKm); x=linspace(-radius,radius,2*n+1);
[X,Y]=meshgrid(x); inside=hypot(X,Y)<=radius+1e-10;
delta=hypot(X(inside),Y(inside))/moonRadius;
bearing=atan2(X(inside),Y(inside));
report=table(string(anchors.SiteId),repmat(nnz(inside),height(anchors),1), ...
    repmat(x(2)-x(1),height(anchors),1), ...
    'VariableNames',{'SiteId','SampleCount','PlotSpacingKm'});
fields=["OriginalAnchorM","RevisedAnchorM","AnchorDifferenceM","MeanDifferenceM", ...
    "RmsDifferenceM","StdDifferenceM","MaxAbsDifferenceM","ChangedPercent"];
for name=fields, report.(name)=zeros(height(anchors),1); end
figures=gobjects(height(anchors),1);
if strlength(options.OutputDirectory)>0 && ~isfolder(options.OutputDirectory)
    mkdir(options.OutputDirectory);
end
for k=1:height(anchors)
    lat0=deg2rad(anchors.LatitudeDeg(k)); lon0=deg2rad(anchors.LongitudeDeg(k));
    lat=asin(min(1,max(-1,sin(lat0).*cos(delta)+cos(lat0).*sin(delta).*cos(bearing))));
    lon=mod(lon0+atan2(sin(bearing).*sin(delta).*cos(lat0), ...
        cos(delta)-sin(lat0).*sin(lat)),2*pi);
    % Pairwise query vectors avoid interpreting a local mesh as an NDGRID.
    old=1000*original(lat(:),lon(:)); new=1000*revised(lat(:),lon(:));
    assert(all(isfinite(old)) && all(isfinite(new)),"clpsDem:Coverage", ...
        "Both DEMs must cover the entire 100-km disk at %s.",anchors.SiteId(k));
    change=new-old;
    report.OriginalAnchorM(k)=1000*original(lat0,mod(lon0,2*pi));
    report.RevisedAnchorM(k)=1000*revised(lat0,mod(lon0,2*pi));
    report.AnchorDifferenceM(k)=report.RevisedAnchorM(k)-report.OriginalAnchorM(k);
    report.MeanDifferenceM(k)=mean(change);
    report.RmsDifferenceM(k)=sqrt(mean(change.^2));
    report.StdDifferenceM(k)=std(change,1);
    report.MaxAbsDifferenceM(k)=max(abs(change));
    report.ChangedPercent(k)=100*nnz(abs(change)>options.ToleranceM)/numel(change);
    zOld=nan(size(X)); zNew=zOld; zChange=zOld;
    zOld(inside)=old; zNew(inside)=new; zChange(inside)=change;

    % One undocked, screen-sized figure per site, rather than nine cramped axes.
    fig=figure("Name",anchors.SiteId(k)+" | CLPS DEM comparison", ...
        "NumberTitle","off","Color","w","WindowStyle","normal", ...
        "Visible",options.Visible,"Units","normalized","Position",[0.04 0.12 0.92 0.76]);
    figures(k)=fig;
    if options.Visible=="on", fig.WindowState="maximized"; end
    layout=tiledlayout(fig,1,3,"TileSpacing","compact","Padding","loose");
    title(layout,sprintf("%s | 100 km search region | RMS change %.3g m", ...
        anchors.SiteId(k),report.RmsDifferenceM(k)),"FontSize",15);
    limits=[min([old;new]) max([old;new])];
    if limits(1)==limits(2), limits=limits+[-1 1]; end
    maxDifference=report.MaxAbsDifferenceM(k);
    if maxDifference<=options.ToleranceM, maxDifference=max(1,options.ToleranceM); end
    values={zOld,zNew,zChange}; labels=["Original","Revised","Revised - original"];
    theta=linspace(0,2*pi,361);
    for j=1:3
        ax=nexttile(layout);
        imagesc(ax,x,x,values{j},"AlphaData",inside);
        set(ax,"YDir","normal","FontSize",11,"Color","w");
        axis(ax,"image"); xlim(ax,[-radius radius]); ylim(ax,[-radius radius]); hold(ax,"on");
        plot(ax,radius*cos(theta),radius*sin(theta),"k--","LineWidth",0.8);
        plot(ax,0,0,"k+","MarkerSize",10,"LineWidth",1.4);
        xlabel(ax,"East (km)"); ylabel(ax,"North (km)");
        title(ax,labels(j),"FontSize",13);
        cb=colorbar(ax,"southoutside");
        if j<3
            colormap(ax,parula(256)); clim(ax,limits);
            cb.Label.String="Elevation (m)";
        else
            % A neutral zero distinguishes no change from positive/negative.
            t=linspace(0,1,129).';
            blue=[0.12 0.32 0.72]; red=[0.72 0.15 0.13];
            cmap=[blue+(1-blue).*t; 1+(red-1).*t(2:end)];
            colormap(ax,cmap); clim(ax,[-maxDifference maxDifference]);
            cb.Label.String="Elevation change (m)";
        end
    end
    drawnow;
    if strlength(options.OutputDirectory)>0
        exportgraphics(fig,fullfile(options.OutputDirectory,anchors.SiteId(k)+"_dem_comparison.png"),"Resolution",180);
    end
end
disp(report);
if strlength(options.OutputDirectory)>0
    writetable(report,fullfile(options.OutputDirectory,"clps_dem_elevation_comparison.csv"));
end
end
