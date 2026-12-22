function plotManuscriptTerrainHorizons(ctx)
% Compare horizons on identical physical sites of the full LOLA discrete PSO best network.
out=ctx.out;
selected=readtable(fullfile(ctx.options.FullStudy,"global_n3_pso","selected_network.csv"));
lat=deg2rad(selected.LatitudeDeg); lon=mod(deg2rad(selected.LongitudeDeg),2*pi);
a=load(ctx.study.config.masterDatabaseFile,"database"); c=a.database.config;
[full,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem,c.moon.radiusKm);
[syn,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.SyntheticDem,c.moon.radiusKm);
[rev,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.UpscaledDem,c.moon.radiusKm);
[az,h1,~,e1]=digitalElevationModel.buildMaximumTerrainHorizonDatabase(lat,lon,full,c.terrain.maximumRangeKm,c.terrain.rangeStepKm,c.terrain.horizonAzimuthStepRad,c.moon.radiusKm);
[az2,h2,~,e2]=digitalElevationModel.buildMaximumTerrainHorizonDatabase(lat,lon,syn,c.terrain.maximumRangeKm,c.terrain.rangeStepKm,c.terrain.horizonAzimuthStepRad,c.moon.radiusKm);
[az3,h3,~,e3]=digitalElevationModel.buildMaximumTerrainHorizonDatabase(lat,lon,rev,c.terrain.maximumRangeKm,c.terrain.rangeStepKm,c.terrain.horizonAzimuthStepRad,c.moon.radiusKm);
if ~isequal(az,az2,az3), error("manuscript:Horizon","Horizon azimuth grids differ."); end
[fig,layout]=journalFigure(2,2,6.5,5.6); clean=onCleanup(@()close(fig)); c=journalColors();
ax=nexttile(layout); b=bar(ax,[e2(:) e3(:) e1(:)]); b(1).FaceColor=c(1,:); b(2).FaceColor=c(2,:); b(3).FaceColor=[.15 .15 .15]; xlabel(ax,"Observer"); ylabel(ax,"Elevation (km)"); journalAxes(ax); yl=ylim(ax); ylim(ax,yl+[-1 1]*.06*diff(yl));
for j=1:numel(lat)
    ax=nexttile(layout); hold(ax,"on"); h(1)=plot(ax,rad2deg(az),rad2deg(h2(j,:)),"--",Color=c(1,:),LineWidth=1.2); h(2)=plot(ax,rad2deg(az),rad2deg(h3(j,:)),"-.",Color=c(2,:),LineWidth=1.2); h(3)=plot(ax,rad2deg(az),rad2deg(h1(j,:)),"-",Color=[.15 .15 .15],LineWidth=1.2);
    title(ax,sprintf("Obs. %d: %.1f%s, %.1f%s",j,rad2deg(lat(j)),char(176),mod(rad2deg(lon(j))+180,360)-180,char(176)));
    xlabel(ax,"Azimuth (deg)"); ylabel(ax,"Horizon (deg)"); xlim(ax,[0 360]); xticks(ax,0:90:360); journalAxes(ax); yl=ylim(ax); ylim(ax,yl+[-1 1]*.04*diff(yl));
end
lg=legend(h,["Synthetic","Revised synthetic","Full LOLA"],Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(out,"dem_profile_comparison.eps"));
end