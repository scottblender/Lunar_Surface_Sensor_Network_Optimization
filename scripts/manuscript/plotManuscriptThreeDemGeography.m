function plotManuscriptThreeDemGeography(ctx)
% Compare the same locations, color scale and physical elevation datum.
paths=[ctx.options.SyntheticDem,ctx.options.UpscaledDem,ctx.options.FullDem];
names=["Original synthetic","Revised synthetic","Full LOLA"];
% Sample the displayed terrain at quarter-degree spacing for print.
[lon,lat]=meshgrid(-180:.25:180,-90:.25:90); z=cell(1,3);
for k=1:3
    [dem,~]=digitalElevationModel.loadTriaxialLunarDem(paths(k));
    z{k}=dem(deg2rad(lat),mod(deg2rad(lon),2*pi));
end
% Compare the full-LOLA and original-synthetic best networks at common locations.
networks=cell(1,2); sources=[ctx.options.SyntheticStudy,ctx.options.FullStudy]; summaries={ctx.syn,ctx.full};
for j=1:2
    t=summaries{j}; xy=zeros(0,2);
    for d=["clps_fixed","clps","global"]
        r=t(t.domain==d & t.networkSize==3,:); [~,i]=min(r.objective);
        selected=readtable(fullfile(sources(j),r.name(i),"selected_network.csv"));
        xy=[xy; selected.LatitudeDeg,mod(selected.LongitudeDeg+180,360)-180];
    end
    networks{j}=unique(xy,"rows");
end
limits=[min(cellfun(@(v)min(v,[],"all"),z)) max(cellfun(@(v)max(v,[],"all"),z))];
[fig,layout]=journalFigure(3,1,7.0,8.8); clean=onCleanup(@()close(fig));
for k=1:3
    ax=nexttile(layout); imagesc(ax,[-180 180],[-90 90],z{k},limits); axis(ax,"xy"); axis(ax,"image"); hold(ax,"on"); colormap(ax,turbo);
    a=scatter(ax,mod(ctx.anchors.LongitudeDeg+180,360)-180,ctx.anchors.LatitudeDeg,180,"o",MarkerFaceColor="w",MarkerEdgeColor=[.15 .15 .15],LineWidth=1.3,Clipping="off");
    b=scatter(ax,networks{1}(:,2),networks{1}(:,1),110,"m","s",LineWidth=2.0,Clipping="off");
    h=scatter(ax,networks{2}(:,2),networks{2}(:,1),55,"k","+",LineWidth=2.0,Clipping="off");
    title(ax,names(k)); xticks(ax,-180:60:180); yticks(ax,-90:45:90); journalAxes(ax); yticks(ax,-90:45:90); yticklabels(ax,string(-90:45:90)); xtickangle(ax,0); if k==2, ylabel(ax,"Latitude (deg)"); end; if k<3, xticklabels(ax,[]); ax.XTick=[]; end
end
cb=colorbar(ax); cb.Layout.Tile="east"; cb.Label.String="Elevation (km)";
xlabel(layout,"East longitude (deg)"); cb.FontSize=8;
lg=legend([a b h],["CLPS reference","Synthetic-selected","LOLA-selected"],Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"three_dem_geographic_comparison.eps"),true);
end
