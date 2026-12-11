function file=plotManuscriptFeBudget(ctx)
t=readtable(fullfile(ctx.options.SearchDirectory,"fe_budget_summary.csv")); out=ctx.out;
[fig,layout,cleanup]=paperLayout(2,2,5.6); %#ok<ASGLU>
labels=["Mean final objective","Mean runtime per run (s)","Mean distance IQR (km)","Marginal efficiency"];
values=[t.MeanFinalObjective,t.MeanSolverSecondsPerRun,t.MeanIQRKm,t.Efficiency];
for k=1:numel(labels)
    ax=nexttile(layout);
    plotSeries(ax,t.RequestedFE,values(:,k),"Requested FE per run",labels(k));
    stylePanel(ax);
    if k==4, yline(ax,0,":"); end
end
file=exportPaper(fig,out,"fe_budget_comparison",5.6);
end


function [fig,layout,cleanup]=paperLayout(rows,columns,height)
fig=figure("Visible","off","Color","white","Units","inches","Position",[1 1 7.5 height]);
cleanup=onCleanup(@()close(fig));
layout=tiledlayout(fig,rows,columns,"TileSpacing","compact","Padding","compact");
end

function plotSeries(ax,x,y,xLabel,yLabel)
style=publicationPlotStyle();
plot(ax,x,y,"-o","Color",style.blueColor,"LineWidth",1.4,"MarkerSize",4);
xlabel(ax,xLabel); ylabel(ax,yLabel);
if xLabel=="Independent runs", setRunTicks(ax,x); else, xticks(ax,x); end
end

function setRunTicks(ax,x)
ax.XScale="log";
xticks(ax,x);
xticklabels(ax,string(x));
end

function stylePanel(ax)
ax.TickDir="out";
ax.Box="off";
grid(ax,"on");
end

function file=exportPaper(fig,out,stem,height)
file=fullfile(out,stem+".eps");
exportManuscriptReviewFigure(fig,file,7.5,height);
end
