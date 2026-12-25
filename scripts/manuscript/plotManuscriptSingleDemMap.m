function plotInfo=plotManuscriptSingleDemMap(ctx,demFile,stem)
% Identical physical extent, elevation scale and typography for all DEMs.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(demFile,1737.4,24,48);
[lon,lat]=meshgrid(-180:.5:180,-90:.5:90);
z=double(dem(deg2rad(lat),mod(deg2rad(lon),2*pi)));
[fig,L]=journalFigure(1,1,6.5,3.75); clean=onCleanup(@()close(fig));
ax=nexttile(L); imagesc(ax,[-180 180],[-90 90],z,[-10 12]);
axis(ax,"xy"); axis(ax,"image"); colormap(ax,turbo(256));
xlabel(ax,"East longitude (deg)"); ylabel(ax,"Latitude (deg)");
xticks(ax,-180:60:180); yticks(ax,-90:30:90); xtickangle(ax,0); journalAxes(ax);
cb=colorbar(ax); cb.Layout.Tile="east"; cb.Label.String="Elevation (km)";
cb.Ticks=-10:5:10; cb.FontName="Arial"; cb.FontSize=9; cb.Label.FontSize=9.5;
outputFile=fullfile(ctx.out,stem+".eps");
outputFile=exportJournalFigure(fig,outputFile,true);
plotInfo=struct(); plotInfo.(char(stem))=struct("figure",[],"outputFile",string(outputFile));
end