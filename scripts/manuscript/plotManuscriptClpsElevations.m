function plotManuscriptClpsElevations(ctx)
anchors=ctx.anchors; out=ctx.out;
[dem1,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.SyntheticDem);
[dem2,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.UpscaledDem);
[dem3,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem); dem={dem1,dem2,dem3};
distance=(-100:0.25:100).'; R=1737.4; n=height(anchors); data=table();
[fig,layout]=journalFigure(ceil(n/2),2,6.5,5.8); clean=onCleanup(@()close(fig));
colors=[.17 .42 .70;.80 .39 .10;.12 .14 .16]; styles=["--","-.","-"]; h=gobjects(3,1);
for k=1:n
    phi=deg2rad(anchors.LatitudeDeg(k)); lam=deg2rad(anchors.LongitudeDeg(k)); delta=distance/R;
    lat=asin(sin(phi).*cos(delta)); lon=mod(lam+atan2(sin(delta).*cos(phi),cos(delta)-sin(phi).*sin(lat)),2*pi);
    z=zeros(numel(distance),3);
    for j=1:3, z(:,j)=dem{j}(lat,lon); end
    if any(~isfinite(z),"all"), error("manuscript:Transect","Nonfinite DEM value at %s.",anchors.SiteId(k)); end
    data=[data;table(repmat(anchors.SiteId(k),numel(distance),1),repmat(anchors.Mission(k),numel(distance),1), ...
        distance,rad2deg(lat),wrap(rad2deg(lon)),z(:,1),z(:,2),z(:,3), ...
        'VariableNames',{'SiteId','Mission','DistanceKm','LatitudeDeg','LongitudeDeg','OriginalSyntheticKm','UpscaledSyntheticKm','FullLolaKm'})];
    ax=nexttile(layout); hold(ax,"on");
    for j=1:3, h(j)=plot(ax,distance,z(:,j),styles(j),Color=colors(j,:),LineWidth=1.45); end
    xline(ax,0,":","HandleVisibility","off"); grid(ax,"on"); ids=["IM3","BGM1","BGM2","BGM3","POLE_MOUTON"]; names=["IM-3","Blue Ghost 1","Blue Ghost 2","Blue Ghost 3","Mons Mouton proxy"]; [ok,j]=ismember(anchors.SiteId(k),ids); if ok, title(ax,names(j)); else, title(ax,anchors.SiteId(k)); end
    xlim(ax,[-100 100]); xticks(ax,-100:50:100); journalAxes(ax); yl=ylim(ax); ylim(ax,yl+[-1 1]*.04*diff(yl));
end
lg=legend(h,["Original synthetic","Upscaled synthetic","Full LOLA"],"Orientation","horizontal","Box","off");
lg.Layout.Tile="south";
xlabel(layout,"Signed surface distance (km)"); ylabel(layout,"Elevation (km)"); lg.FontSize=8;
exportJournalFigure(fig,fullfile(out,"clps_dem_elevation_profiles.eps"));
writetable(data,fullfile(out,"clps_dem_elevation_profiles.csv"));
end


function x=wrap(x)
x=mod(x+180,360)-180;
end
