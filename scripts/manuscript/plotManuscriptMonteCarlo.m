function plotManuscriptMonteCarlo(ctx)
% One common N_s=3 random reference cohort; one nominal horizontal line
% per design domain. AAS conference Fig. 14 format.
refs=loadManuscriptGlobalMonteCarlo(ctx);
r=refs{find(cellfun(@(a)a.size==3,refs),1)}.objectives;
three=ctx.best(ctx.best.networkSize==3,:);
[fig,L]=journalFigure(1,3,6.5,2.95); closeFig=onCleanup(@()close(fig));
c=journalColors(); labels=["Fixed CLPS","100-km CLPS","Global"];
limits=[min([r(:);three.objective])-0.5 max([r(:);three.objective])+0.5];
for k=1:3
    ax=nexttile(L); hold(ax,"on");
    b=boxchart(ax,ones(size(r)),r,BoxFaceColor=.78+.22*c(1,:),BoxFaceAlpha=1,MarkerColor=[.45 .45 .45],MarkerStyle=".",LineWidth=.8,BoxWidth=.45);
    plot(ax,[.775 1.225],repmat(median(r),1,2),Color=[.15 .15 .15],LineWidth=1.1,HandleVisibility="off");
    h=plot(ax,[.63 1.37],repmat(three.objective(k),1,2),Color=c(2,:),LineWidth=1.6);
    xlim(ax,[.45 1.55]); ylim(ax,limits); xticks(ax,1); xticklabels(ax,labels(k)); journalAxes(ax);
    if k>1, yticklabels(ax,[]); end
end
ylabel(L,"Objective, J"); lg=legend([b h],["Global random networks (1,000)","Best discrete network"],Orientation="horizontal",Box="off");
lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"global_monte_carlo_comparison.eps"));
end
