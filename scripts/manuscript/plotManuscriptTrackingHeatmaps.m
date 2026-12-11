function plotManuscriptTrackingHeatmaps(rms,observable,objects,networks,out,file)
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,2,1,"TileSpacing","compact","Padding","compact");
ax=nexttile(layout); imagesc(ax,log10(max(rms,realmin))); colormap(ax,turbo); cb=colorbar(ax); cb.Label.String="log_{10} position RMSE (m)";
xticks(ax,1:numel(networks)); xticklabels(ax,networks); xtickangle(ax,25); yticks(ax,1:numel(objects)); yticklabels(ax,objects); title(ax,"Position estimation error");
ax=nexttile(layout); imagesc(ax,observable,[0 100]); colormap(ax,parula); cb=colorbar(ax); cb.Label.String="Observable epochs (%)";
xticks(ax,1:numel(networks)); xticklabels(ax,networks); xtickangle(ax,25); yticks(ax,1:numel(objects)); yticklabels(ax,objects); title(ax,"Observation coverage");
exportManuscriptFigure(fig,fullfile(out,file),8.0,max(5.5,.25*numel(objects)+3.5),true);
end
