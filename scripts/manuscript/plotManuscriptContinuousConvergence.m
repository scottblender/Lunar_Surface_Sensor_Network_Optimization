function plotManuscriptContinuousConvergence(ctx)
% Median best-so-far objective and IQR from the completed common-prior runs.
t=readtable(fullfile(ctx.options.ContinuousStudy,"continuous_discrete_convergence.csv"),TextType="string");
[fig,layout]=journalFigure(1,2,6.5,2.8); clean=onCleanup(@()close(fig));
colors=[.17 .42 .70;.80 .39 .10]; styles=["--","-"];
for d=["LOLA","Synthetic"]
    ax=nexttile(layout); hold(ax,"on"); grid(ax,"on");
    for j=1:2
        forms=["Discrete","Continuous"]; r=t(t.DEM==d & t.Formulation==forms(j),:);
        r=r(isfinite(r.Median),:);
        patch(ax,[r.FE;flipud(r.FE)],[r.Q25;flipud(r.Q75)],.82+.18*colors(j,:),EdgeColor="none",HandleVisibility="off");
        plot(ax,r.FE,r.Median,styles(j),Color=colors(j,:),LineWidth=1.5,DisplayName=forms(j));
    end
    xlim(ax,[0 18000]); xticks(ax,0:4500:18000); xticklabels(ax,string((0:4500:18000)/1000)); title(ax,d); journalAxes(ax);
end
xlabel(layout,"Function evaluations (thousands)"); ylabel(layout,"Objective, J"); lg=legend(ax,Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"continuous_discrete_convergence.eps"));
end
