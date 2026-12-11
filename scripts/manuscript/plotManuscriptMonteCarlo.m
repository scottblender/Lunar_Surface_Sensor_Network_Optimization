function plotManuscriptMonteCarlo(ctx)
refs=loadManuscriptGlobalMonteCarlo(ctx);
style=publicationPlotStyle(); fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
ax=nexttile(layout); hold(ax,"on"); grid(ax,"on");
r=refs{find(cellfun(@(v)v.size==3,refs),1)}.objectives;
three=ctx.best(ctx.best.networkSize==3,:);
for k=1:height(three)
    boxchart(ax,repmat(k,numel(r),1),r,BoxFaceColor=style.blueColor);
    scatter(ax,k,three.objective(k),45,style.redColor,"filled");
end
xticks(ax,1:3); xticklabels(ax,["Fixed CLPS","100-km CLPS","Global"]); ylabel(ax,"Negative information gain"); title(ax,"Three-sensor design domains");
ax=nexttile(layout); hold(ax,"on"); grid(ax,"on");
globalRows=sortrows(ctx.best(ctx.best.domain=="global",:),"networkSize");
for k=1:height(globalRows)
    n=globalRows.networkSize(k); r=refs{find(cellfun(@(v)v.size==n,refs),1)}.objectives;
    boxchart(ax,repmat(k,numel(r),1),r,BoxFaceColor=style.blueColor);
    scatter(ax,k,globalRows.objective(k),45,style.redColor,"filled");
end
xticks(ax,1:height(globalRows)); xticklabels(ax,string(globalRows.networkSize)); xlabel(ax,"Number of observers"); ylabel(ax,"Negative information gain"); title(ax,"Global networks");
exportManuscriptFigure(fig,fullfile(ctx.out,"global_monte_carlo_comparison.eps"),7.5,3.4,true);
end
