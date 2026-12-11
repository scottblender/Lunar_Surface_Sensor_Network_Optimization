function plotManuscriptGlobalPolarLocations(ctx)
% Best global network in each size on both lunar polar projections.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
rows=ctx.best(ctx.best.domain=="global",:); rows=sortrows(rows,"networkSize");
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,2,height(rows),"TileSpacing","compact","Padding","compact");
style=publicationPlotStyle(); style.axisFontSize=7;
for h=1:2
    north=h==2; hemi="south"; edges=-90:10:0;
    if north, hemi="north"; edges=0:10:90; end
    for k=1:height(rows)
        ax=nexttile(layout); plotPolarSelectionMap(ax,zeros(9,12),edges,0:30:360,dem,style,hemi);
        v=readtable(fullfile(ctx.options.FullStudy,rows.name(k),"selected_network.csv"));
        keep=v.LatitudeDeg<0; if north, keep=v.LatitudeDeg>=0; end
        lat=v.LatitudeDeg(keep); lon=v.LongitudeDeg(keep);
        radius=(lat+90)/90; if north, radius=(90-lat)/90; end
        scatter3(ax,radius.*sind(lon),radius.*cosd(lon),4*ones(size(radius)),18,style.redColor,"filled",MarkerEdgeColor="w");
        title(ax,sprintf("%s, N_s=%d",hemi,rows.networkSize(k)));
    end
end
exportManuscriptFigure(fig,fullfile(ctx.out,"global_discrete_polar_locations.eps"),11,4.4,true);
end
