function plotManuscriptTrackingHeatmaps(rms,observable,objects,networks,out,file)
% Logarithmic color mapping with physical RMSE tick labels (not log values).
[fig,L]=journalFigure(2,1,6.5,5.6+(numel(objects)>8)*2.8); clean=onCleanup(@()close(fig));
networks=replace(string(networks),["Fixed CLPS","clps","global","Global"],["Fixed","CLPS","G","G"]);
networks=replace(networks,["G ","Fixed ","CLPS "],["G","F","C"]);
positive=rms(isfinite(rms)&rms>0); if isempty(positive), error("journal:RMSE","No positive values."); end
lo=floor(log10(min(positive))); hi=ceil(log10(max(positive))); if hi==lo, hi=lo+1; end
show=1:numel(objects);
if numel(objects)>10
    show=1:3:numel(objects);
end
ax=nexttile(L); imagesc(ax,log10(max(rms,realmin)),[lo hi]); colormap(ax,turbo); cb=colorbar(ax);
cb.Ticks=lo:hi; cb.TickLabels=compose("%.6g",10.^(lo:hi)); cb.Label.String="Position RMSE (m)"; cb.FontSize=8; 
xticks(ax,1:numel(networks)); xticklabels(ax,[]); yticks(ax,show); yticklabels(ax,objects(show)); journalAxes(ax); ax.YAxis.TickLabelRotation=0;
ax=nexttile(L); imagesc(ax,observable,[0 100]); colormap(ax,turbo); cb=colorbar(ax); cb.Ticks=0:25:100; cb.Label.String="Observable epochs (%)"; cb.FontSize=8;
xticks(ax,1:numel(networks)); xticklabels(ax,networks); xtickangle(ax,0); yticks(ax,show); yticklabels(ax,objects(show)); journalAxes(ax); ax.YAxis.TickLabelRotation=0;
xlabel(L,"Network (F = fixed, C = CLPS, G = global)");
exportJournalFigure(fig,fullfile(out,file),true);
end