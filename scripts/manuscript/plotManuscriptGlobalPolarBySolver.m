function plotManuscriptGlobalPolarBySolver(ctx,solver,hemi)
% Appendix: all network sizes for the individual solver and hemisphere.
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem); sizes=unique(ctx.full.networkSize(ctx.full.domain=="global"));
[fig,L]=journalFigure(2,3,6.5,5.6); clean=onCleanup(@()close(fig));
for n=sizes(:).'
    c=ctx.full(ctx.full.domain=="global" & ctx.full.networkSize==n & ctx.full.optimizer==solver,:);
    [f,xy]=collectManuscriptSelectionFrequency(ctx,c.name,hemi);
    ax=nexttile(L); journalPolarPanel(ax,dem,f,xy,hemi);
    title(ax,sprintf("N_s = %d",n),FontSize=8.5,FontWeight="normal");
end
L.OuterPosition=[0 .15 1 .85];
journalPolarKey(fig);
exportJournalFigure(fig,fullfile(ctx.out,"global_polar_"+lower(solver)+"_"+hemi+".eps"),true);
end