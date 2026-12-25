function plotManuscriptClpsPolarLocations(ctx)
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
[fig,L]=journalFigure(2,3,6.5,5.6); clean=onCleanup(@()close(fig)); solvers=["GA","PSO","ABC"]; labels=["GA","PSO","ABCO"];
L.TileSpacing="compact"; L.Padding="compact";
anchors=[ctx.anchors.LatitudeDeg,ctx.anchors.LongitudeDeg];
for hemi=["south","north"]
    for k=1:3
        c=ctx.full(ctx.full.domain=="clps" & ctx.full.optimizer==solvers(k),:);
        [f,xy]=collectManuscriptSelectionFrequency(ctx,c.name,hemi);
        ax=nexttile(L); journalPolarPanel(ax,dem,f,xy,hemi,anchors); title(ax,upper(extractBefore(hemi,2))+extractAfter(hemi,1)+" | "+labels(k),FontSize=8.5,FontWeight="normal");
    end
end
L.OuterPosition=[0 .19 1 .81];
journalPolarKey(fig);
% Match the plotted marker sizes and use a separate key clear of the scale bars.
key=axes(fig,Units="normalized",Position=[.15 .125 .70 .055]);
hold(key,"on"); xlim(key,[0 1]); ylim(key,[0 1]); axis(key,"off");
scatter(key,.09,.5,115,"w","o","filled",MarkerEdgeColor=[.12 .12 .12],LineWidth=1.15);
text(key,.13,.5,"CLPS reference",FontName="Arial",FontSize=10.5,VerticalAlignment="middle");
scatter(key,.58,.5,58,[.76 .12 .12],"filled",MarkerEdgeColor=[.20 .04 .04],LineWidth=.75);
text(key,.62,.5,"Selected site",FontName="Arial",FontSize=10.5,VerticalAlignment="middle");
exportJournalFigure(fig,fullfile(ctx.out,"clps_polar_frequency.eps"),true);
end