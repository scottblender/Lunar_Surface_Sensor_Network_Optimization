function plotManuscriptTerrainHorizons(ctx)
% Compare horizons on identical physical sites of the full LOLA discrete PSO winner.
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
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,2,2,"TileSpacing","compact","Padding","compact");
ax=nexttile(layout); bar(ax,[e2(:) e3(:) e1(:)]); xlabel(ax,"Observer"); ylabel(ax,"Elevation (km)"); legend(ax,["Synthetic","Revised synthetic","Full LOLA"],"Location","best");
for j=1:numel(lat)
    ax=nexttile(layout); plot(ax,rad2deg(az),rad2deg(h2(j,:)),"--",rad2deg(az),rad2deg(h3(j,:)),"-.",rad2deg(az),rad2deg(h1(j,:)),"-",LineWidth=1.3);
    title(ax,sprintf("Observer %d (%.1f, %.1f deg)",j,rad2deg(lat(j)),mod(rad2deg(lon(j))+180,360)-180));
    xlabel(ax,"Azimuth (deg)"); ylabel(ax,"Horizon (deg)"); grid(ax,"on");
end
exportManuscriptFigure(fig,fullfile(out,"dem_profile_comparison.eps"),7.5,5.0,true);
end
