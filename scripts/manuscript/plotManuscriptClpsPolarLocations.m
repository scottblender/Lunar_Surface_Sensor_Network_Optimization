function plotManuscriptClpsPolarLocations(ctx)
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
[fig,L]=journalFigure(2,3,6.5,5.6); clean=onCleanup(@()close(fig)); solvers=["GA","PSO","ABC"]; labels=["GA","PSO","ABCO"];
for hemi=["south","north"]
    for k=1:3
        c=ctx.full(ctx.full.domain=="clps" & ctx.full.optimizer==solvers(k),:);
        [f,xy]=collectManuscriptSelectionFrequency(ctx,c.name,hemi);
        ax=nexttile(L); journalPolarPanel(ax,dem,f,xy,hemi); title(ax,upper(extractBefore(hemi,2))+extractAfter(hemi,1)+" | "+labels(k),FontSize=8.5,FontWeight="normal");
    end
end
L.OuterPosition=[0 .15 1 .85];
journalPolarKey(fig);
exportJournalFigure(fig,fullfile(ctx.out,"clps_polar_frequency.eps"),true);
end