function plotManuscriptContinuousLocations(ctx)
% Gray: selected coordinates from all independent runs; red: overall best network.
a=load(fullfile(ctx.options.ContinuousStudy,"continuous_study.mat"),"report"); r=a.report;
[fig,layout]=journalFigure(2,2,6.5,5.0); clean=onCleanup(@()close(fig));
names=["Full LOLA","Synthetic"]; forms=["Discrete","Continuous"];
for d=1:2
    for j=1:2
        if j==1, records=r.discrete{d}; else, records=r.continuous{d}; end
        ax=nexttile(layout); hold(ax,"on");
        scores=cellfun(@(v)v.objective,records); [~,i]=min(scores);
        for k=1:numel(records)
            xy=rad2deg(records{k}.xy); a1=scatter(ax,mod(xy(:,2)+180,360)-180,xy(:,1),10,[.65 .65 .65],"filled");
        end
        xy=rad2deg(records{i}.xy); a2=scatter(ax,mod(xy(:,2)+180,360)-180,xy(:,1),48,[.8 .15 .10],"filled",MarkerEdgeColor="k");
        xlim(ax,[-180 180]); ylim(ax,[-90 90]); xticks(ax,-180:90:180); yticks(ax,-90:45:90); journalAxes(ax);
        title(ax,names(d)+" "+forms(j));
    end
end
xlabel(layout,"East longitude (deg)"); ylabel(layout,"Latitude (deg)");
lg=legend([a1 a2],["Independent runs","Best network"],Orientation="horizontal",Box="off"); lg.Layout.Tile="north"; lg.FontSize=8;
exportJournalFigure(fig,fullfile(ctx.out,"continuous_discrete_locations.eps"));
end
