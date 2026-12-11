function plotManuscriptContinuousConvergence(ctx)
% Median best-so-far objective and IQR from the completed common-prior runs.
t=readtable(fullfile(ctx.options.ContinuousStudy,"continuous_discrete_convergence.csv"),TextType="string");
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
colors=[.17 .42 .70;.80 .39 .10]; styles=["--","-"];
for d=["LOLA","Synthetic"]
    ax=nexttile(layout); hold(ax,"on"); grid(ax,"on");
    for j=1:2
        forms=["Discrete","Continuous"]; r=t(t.DEM==d & t.Formulation==forms(j),:);
        r=r(isfinite(r.Median),:);
        patch(ax,[r.FE;flipud(r.FE)],[r.Q25;flipud(r.Q75)],.82+.18*colors(j,:),EdgeColor="none",HandleVisibility="off");
        plot(ax,r.FE,r.Median,styles(j),Color=colors(j,:),LineWidth=1.5,DisplayName=forms(j));
    end
    xlabel(ax,"Function evaluations"); ylabel(ax,"Negative information gain"); title(ax,d); legend(ax,"Location","best");
end
exportManuscriptFigure(fig,fullfile(ctx.out,"continuous_discrete_convergence.eps"),7.5,3.2,true);
end
