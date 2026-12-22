function plotManuscriptDomainLocations(ctx)
% Best networks by geographic domain, undistorted equirectangular maps, common scale.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
[lon,lat]=meshgrid(-180:0.5:180,-90:0.5:90); z=dem(deg2rad(lat),mod(deg2rad(lon),2*pi));
[fig,L]=journalFigure(3,1,6.5,7.2); clean=onCleanup(@()close(fig));
r=ctx.best(ctx.best.networkSize==3,:); labels=["Fixed CLPS","100-km CLPS","Global"]; c=journalColors();
for k=1:3
    ax=nexttile(L); imagesc(ax,[-180 180],[-90 90],z,[-10 12]); axis(ax,"xy"); axis(ax,"image"); hold(ax,"on"); colormap(ax,gray);
    t=readtable(fullfile(ctx.options.FullStudy,r.name(k),"selected_network.csv"));
    a=scatter(ax,mod(ctx.anchors.LongitudeDeg+180,360)-180,ctx.anchors.LatitudeDeg,120,"o",MarkerFaceColor="w",MarkerEdgeColor=[.15 .15 .15],LineWidth=1.2,Clipping="off");
    b=scatter(ax,mod(t.LongitudeDeg+180,360)-180,t.LatitudeDeg,50,c(2,:),"filled",MarkerEdgeColor=[.2 .2 .2],LineWidth=.8,Clipping="off");
    xticks(ax,-180:60:180); xtickangle(ax,0); yticks(ax,-90:30:90); xlim(ax,[-180 180]); ylim(ax,[-90 90]); title(ax,labels(k)); journalAxes(ax);
    if k<3, xticklabels(ax,[]); end
end
xlabel(L,"East longitude (deg)"); ylabel(L,"Latitude (deg)"); cb=colorbar(ax); cb.Layout.Tile="east"; cb.Label.String="Elevation (km)"; cb.FontSize=8;
lg=legend([a b],["CLPS reference","Selected network"],Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"full_lola_domain_locations.eps"),true);
end