function file=plotManuscriptCpuGpu(ctx)
paired=readtable(fullfile(ctx.options.SearchDirectory,"cpu_gpu_runs.csv"));
checkpoints=readtable(fullfile(ctx.options.SearchDirectory,"cpu_gpu_checkpoints.csv")); out=ctx.out;
[fig,layout,cleanup]=paperLayout(1,2,3.8); %#ok<ASGLU>
style=publicationPlotStyle();
ax=nexttile(layout);
group=[ones(height(paired),1);2*ones(height(paired),1)];
boxchart(ax,group,[paired.CPUSolverSeconds;paired.GPUSolverSeconds],"BoxFaceColor",style.blueColor);
xticks(ax,[1 2]); xticklabels(ax,["CPU","GPU"]);
ylabel(ax,"Solver runtime per run (s)"); stylePanel(ax);
ax=nexttile(layout);
hold(ax,"on");
plot(ax,checkpoints.RecordedFE,checkpoints.MeanCPUObjective,"-","Color",style.blueColor,"LineWidth",1.4);
plot(ax,checkpoints.RecordedFE,checkpoints.MeanGPUObjective,"--","Color",style.orangeColor,"LineWidth",1.4);
xlabel(ax,"Recorded FE"); ylabel(ax,"Mean best objective");
xticks(ax,0:2000:6000); xlim(ax,[0 6300]); xtickangle(ax,0);
legend(ax,["CPU","GPU"],"Location","best","Box","off"); stylePanel(ax);
file=exportPaper(fig,out,"cpu_gpu_comparison",3.8);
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
xticklabels(ax,string(x));
end

function stylePanel(ax)
ax.TickDir="out";
ax.Box="off";
grid(ax,"on");
end

function file=exportPaper(fig,out,stem,height)
file=fullfile(out,stem+".eps");
file=exportManuscriptReviewFigure(fig,file,7.5,height);
end