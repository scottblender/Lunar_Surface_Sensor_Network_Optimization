function plotManuscriptMonteCarloBySize(ctx)
% One size-matched reference distribution per panel, with the three solver
% nominal values shown as horizontal lines; independent vertical scales.
refs=loadManuscriptGlobalMonteCarlo(ctx); sizes=unique(ctx.full.networkSize(ctx.full.domain=="global"));
[fig,L]=journalFigure(2,3,6.5,5.1); clean=onCleanup(@()close(fig)); c=journalColors();
solvers=["GA","PSO","ABC"]; styles=["-","--",":"];
for n=sizes(:).'
    ax=nexttile(L); hold(ax,"on");
    r=refs{find(cellfun(@(a)a.size==n,refs),1)}.objectives;
    b=boxchart(ax,ones(size(r)),r,BoxFaceColor=[.86 .88 .91],BoxFaceAlpha=1,MarkerStyle=".",MarkerColor=[.55 .55 .55],BoxWidth=.44);
    plot(ax,[.78 1.22],repmat(median(r),1,2),Color=[.15 .15 .15],LineWidth=1.1,HandleVisibility="off");
    handles=gobjects(1,3); values=r(:);
    for k=1:3
        v=ctx.full.objective(ctx.full.domain=="global" & ctx.full.networkSize==n & ctx.full.optimizer==solvers(k));
        handles(k)=plot(ax,[.61 1.39],[v v],styles(k),Color=c(k,:),LineWidth=1.5); values(end+1)=v;
    end
    pad=max(.07*range(values),.02); ylim(ax,[min(values)-pad max(values)+pad]); xlim(ax,[.5 1.5]); xticks(ax,[]);
    title(ax,sprintf("N_s = %d",n)); journalAxes(ax);
end
ylabel(L,"Objective, J"); lg=legend([b handles],["Random","GA","PSO","ABCO"],Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"global_monte_carlo_by_size.eps"));
end
