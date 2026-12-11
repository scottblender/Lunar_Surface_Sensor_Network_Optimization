function plotManuscriptRevisedSyntheticDem(ctx)
% Third global DEM figure, using the original global-map style.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.UpscaledDem);
[lon,lat]=meshgrid(0:0.5:360,-90:0.5:90); z=dem(deg2rad(lat),deg2rad(lon));
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig)); ax=axes(fig);
imagesc(ax,[0 360],[-90 90],z); axis(ax,"xy"); colormap(ax,turbo); cb=colorbar(ax); cb.Label.String="Elevation (km)";
xlabel(ax,"East longitude (deg)"); ylabel(ax,"Latitude (deg)"); xticks(ax,0:60:360); yticks(ax,-90:30:90);
exportManuscriptFigure(fig,fullfile(ctx.out,"Synthetic_Lunar_DEM_Revised.eps"),9,4.6,true);
end
