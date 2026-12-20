function plotConferenceGains(g,out)
% Plot the separate physical scales, including the unequal 7-to-10 step.
if ~isfolder(fullfile(out,"review_png")), mkdir(fullfile(out,"review_png")); end
[fig,L]=journalFigure(1,2,7.2,2.35); L.Padding="compact"; L.TileSpacing="compact";
c=journalColors(); d=[g.InformationPerSensor g.CoveragePerSensor];
names=["(a) Information, \Delta I / \Delta N_s","(b) Coverage, \Delta C / \Delta N_s (epochs)"];
formats=["%.4f","%.3f"];
for j=1:2
    ax=nexttile(L); bar(ax,1:height(g),d(:,j),.58,FaceColor=c(j,:),EdgeColor="none");
    xticks(ax,1:height(g)); xticklabels(ax,string(g.From)+" to "+string(g.To));
    xlabel(ax,"Change in sensor count"); title(ax,names(j)); journalAxes(ax);
    y=max(abs(d(:,j))); if y==0, y=1; end
    ylim(ax,[min(0,min(d(:,j)))-.001*y max(0,max(d(:,j)))+.24*y]);
    text(ax,(1:height(g)).',d(:,j)+.03*y,compose(formats(j),d(:,j)), ...
        HorizontalAlignment="center",VerticalAlignment="bottom",FontName="Arial",FontSize=10);
end
aasExport(fig,out,"10");
end
