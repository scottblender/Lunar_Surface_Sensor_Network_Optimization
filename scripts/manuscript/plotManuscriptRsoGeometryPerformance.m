function plotManuscriptRsoGeometryPerformance(ctx)
% Per-RSO EKF accuracy and uncertainty versus geometric availability.
% Compare the selected three-sensor networks at an identical sensor count.
cases=ctx.best(ctx.best.networkSize==3,:);
domains=["clps_fixed","clps","global"]; labels=["Fixed CLPS","100-km CLPS","Global"];
colors=journalColors(); markers=["o","s","^"]; data=table();
for k=1:numel(domains)
    r=cases(cases.domain==domains(k),:);
    if height(r)~=1, error("journal:Domain","Missing unique three-sensor best network."); end
    a=load(fullfile(ctx.options.FullStudy,r.name,"ekf_validation.mat"),"validation"); v=a.validation;
    n=numel(v.rmsPositionErrorKm); epochs=numel(v.times);
    available=reshape(v.measurementAvailable,r.networkSize,epochs,n);
    obs=100*reshape(mean(any(available,1),2),n,1);
    data=[data;table(repmat(labels(k),n,1),(1:n).',obs,...
        1000*v.rmsPositionErrorKm(:),1000*mean(v.positionThreeSigmaNormsKm,1).',...
        1e6*v.rmsVelocityErrorKmS(:),1e6*mean(v.velocityThreeSigmaNormsKmS,1).',...
        'VariableNames',{'Domain','RSO','ObservableEpochPercent','PositionRmseM','PositionThreeSigmaM','VelocityRmseMmS','VelocityThreeSigmaMmS'})];
end
[fig,L]=journalFigure(2,2,6.5,5.7); clean=onCleanup(@()close(fig));
vars=["PositionRmseM","PositionThreeSigmaM","VelocityRmseMmS","VelocityThreeSigmaMmS"];
titles=["Position error","Position uncertainty","Velocity error","Velocity uncertainty"];
ylabs=["RMSE (m)","3\sigma (m)","RMSE (mm/s)","3\sigma (mm/s)"];
for j=1:4
    ax=nexttile(L);
    hold(ax,"on");
    h=gobjects(1,3);
    for k=1:3
        t=data(data.Domain==labels(k),:);
        y=t.(vars(j));
        if any(~isfinite(y) | y<=0), error("journal:Performance","Invalid positive EKF metric."); end
        h(k)=scatter(ax,t.ObservableEpochPercent,y,54,colors(k,:),markers(k),"filled", ...
            MarkerEdgeColor=[.20 .20 .20],LineWidth=.45);
    end
    set(ax,"YScale","log");
    logValues=log10(data.(vars(j)));
    padding=max(.08*range(logValues),.03);
    ylim(ax,10.^[min(logValues)-padding max(logValues)+padding]);
    xlim(ax,[0 104]);
    xticks(ax,0:25:100);
    title(ax,titles(j));
    ylabel(ax,ylabs(j));
    journalAxes(ax);
    ax.FontSize=13;
    ax.YLabel.FontSize=14;
end
xlabel(L,"Observable epochs (%)");
lg=legend(h,labels,Orientation="horizontal",Box="off");
lg.Layout.Tile="north";
exportJournalFigure(fig,fullfile(ctx.out,"rso_geometry_performance.eps"));
writetable(data,fullfile(ctx.out,"rso_geometry_performance.csv"));
end