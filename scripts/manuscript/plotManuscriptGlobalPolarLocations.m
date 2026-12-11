function plotManuscriptGlobalPolarLocations(ctx)
% Main summary: 3, 10, 100 sensors, best solver's 50-run cohort.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
[fig,L]=journalFigure(2,3,6.5,5.1); clean=onCleanup(@()close(fig));
for hemi=["south","north"]
    for n=[3 10 100]
        c=ctx.best(ctx.best.domain=="global" & ctx.best.networkSize==n,:);
        [f,xy]=collectManuscriptSelectionFrequency(ctx,c.name,hemi);
        ax=nexttile(L); journalPolarPanel(ax,dem,f,xy,hemi);
        title(ax,sprintf("%s, N_s=%d",capitalize(hemi),n),FontSize=8.5,FontWeight="normal");
    end
end
L.OuterPosition=[0 .13 1 .87];
journalPolarKey(fig);
exportJournalFigure(fig,fullfile(ctx.out,"global_discrete_polar_locations.eps"),true);
end
function s=capitalize(s)
s=upper(extractBetween(s,1,1))+extractAfter(s,1);
end
