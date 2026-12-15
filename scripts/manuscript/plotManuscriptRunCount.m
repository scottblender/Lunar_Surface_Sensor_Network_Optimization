function file=plotManuscriptRunCount(ctx)
t=readtable(fullfile(ctx.options.SearchDirectory,"independent_run_summary.csv")); observers=readtable(fullfile(ctx.options.SearchDirectory,"independent_run_observer_distances.csv")); out=ctx.out;
[fig,layout,cleanup]=paperLayout(3,2,7.8); %#ok<ASGLU>
x=t.IndependentRuns;
ax=nexttile(layout);
plotSeries(ax,x,t.MeanFinalObjective,"Independent runs","Mean final objective"); xlabel(ax,""); stylePanel(ax);
ax=nexttile(layout);
plotSeries(ax,x,t.CumulativeSolverSeconds/3600,"Independent runs","Total solver time (h)"); xlabel(ax,""); stylePanel(ax);
labels=["Median distance (km)","Distance Q_{0.75} (km)","Distance IQR (km)"];
variables=["MedianKm","Q75Km","IQRKm"];
style=publicationPlotStyle();
colors=[style.blueColor;style.orangeColor;style.greenColor];
markers=["-o","--s",":^"];
for k=1:numel(variables)
    ax=nexttile(layout);
    hold(ax,"on");
    values=observers.(variables(k));
    for observer=1:3
        plot(ax,x,values(observers.Observer==observer),markers(observer), ...
            "Color",colors(observer,:),"MarkerSize",4,"LineWidth",1.3);
    end
    xlabel(ax,""); ylabel(ax,labels(k));
    setRunTicks(ax,x);
    stylePanel(ax);
end
xlabel(ax,"Independent runs");
key=legend(ax,["Observer 1","Observer 2","Observer 3"],"Box","off");
key.Layout.Tile=6;
file=exportPaper(fig,out,"independent_run_comparison",7.8);
end


function [fig,layout,cleanup]=paperLayout(rows,columns,height)
fig=figure("Visible","off","Color","white","Units","inches","Position",[1 1 7.5 height]);
cleanup=onCleanup(@()close(fig));
layout=tiledlayout(fig,rows,columns,"TileSpacing","loose","Padding","loose");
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
labels=string(x); labels(x==1000)="1k"; xticklabels(ax,labels); xtickangle(ax,0); xlim(ax,[15 1250]);
end

function stylePanel(ax)
ax.TickDir="out";
ax.Box="off";
grid(ax,"on"); yl=ylim(ax); ylim(ax,yl+[-1 1]*.04*diff(yl));
end

function file=exportPaper(fig,out,stem,height)
file=fullfile(out,stem+".eps");
file=exportManuscriptReviewFigure(fig,file,7.5,height);
end