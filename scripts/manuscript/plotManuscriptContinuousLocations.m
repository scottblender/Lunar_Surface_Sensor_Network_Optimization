function plotManuscriptContinuousLocations(ctx)
% Gray: selected coordinates from all independent runs; red: overall best network.
a=load(fullfile(ctx.options.ContinuousStudy,"continuous_study.mat"),"report"); r=a.report;
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,2,2,"TileSpacing","compact","Padding","compact");
names=["Full LOLA","Synthetic"]; forms=["Discrete","Continuous"];
for d=1:2
    for j=1:2
        if j==1, records=r.discrete{d}; else, records=r.continuous{d}; end
        ax=nexttile(layout); hold(ax,"on");
        scores=cellfun(@(v)v.objective,records); [~,i]=min(scores);
        for k=1:numel(records)
            xy=rad2deg(records{k}.xy); scatter(ax,mod(xy(:,2)+180,360)-180,xy(:,1),10,[.65 .65 .65],"filled");
        end
        xy=rad2deg(records{i}.xy); scatter(ax,mod(xy(:,2)+180,360)-180,xy(:,1),48,[.8 .15 .10],"filled",MarkerEdgeColor="k");
        xlim(ax,[-180 180]); ylim(ax,[-90 90]); xlabel(ax,"Longitude (deg)"); ylabel(ax,"Latitude (deg)"); grid(ax,"on");
        title(ax,names(d)+" "+forms(j));
    end
end
exportManuscriptFigure(fig,fullfile(ctx.out,"continuous_discrete_locations.eps"),7.5,5.2,true);
end
