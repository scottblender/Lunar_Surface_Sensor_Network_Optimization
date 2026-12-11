function plotManuscriptGlobalNetworkBoxplots(ctx)
% Independent optimizer-run distributions, NOT Monte Carlo random networks.
sizes=unique(ctx.full.networkSize(ctx.full.domain=="global")); solvers=["GA","PSO","ABC"]; c=journalColors();
[fig,L]=journalFigure(3,2,6.5,6.8); clean=onCleanup(@()close(fig));
for n=sizes(:).'
    ax=nexttile(L); hold(ax,"on");
    for k=1:3
        r=ctx.full(ctx.full.domain=="global" & ctx.full.networkSize==n & ctx.full.optimizer==solvers(k),:);
        t=readtable(fullfile(ctx.options.FullStudy,r.name,"independent_runs.csv"));
        if height(t)~=ctx.study.config.numberOfRuns, error("journal:Runs","Incomplete independent runs."); end
        boxchart(ax,repmat(k,height(t),1),t.objective,BoxFaceColor=.78+.22*c(k,:),BoxFaceAlpha=1,MarkerStyle=".",MarkerColor=c(k,:),BoxWidth=.48);
        plot(ax,[k-.24 k+.24],repmat(median(t.objective),1,2),Color=[.15 .15 .15],LineWidth=1.1,HandleVisibility="off");
    end
    xlim(ax,[.45 3.55]); xticks(ax,1:3); xticklabels(ax,["GA","PSO","ABCO"]);
    title(ax,sprintf("N_s = %d",n)); journalAxes(ax); yl=ylim(ax); ylim(ax,yl+[-1 1]*.05*diff(yl));
end
ylabel(L,"Final objective, J");
exportJournalFigure(fig,fullfile(ctx.out,"global_network_boxplots.eps"));
end