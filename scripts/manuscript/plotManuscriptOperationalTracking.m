function plotManuscriptOperationalTracking(ctx,results)
arguments
    ctx struct
    results table = table()
end
if isempty(results), results=evaluateManuscriptOperationalNetworks(ctx); end
cases=ctx.best; names=unique(results.Spacecraft,"stable"); rms=zeros(numel(names),height(cases)); obs=rms;
labels=strings(1,height(cases));
for k=1:height(cases)
    r=results(results.Case==cases.name(k),:); [ok,i]=ismember(names,r.Spacecraft);
    if ~all(ok), error("operational:Missing","Incomplete operational validation."); end
    rms(:,k)=r.PositionRmseM(i); obs(:,k)=r.ObservableEpochPercent(i);
    labels(k)=replace(cases.domain(k),"clps_fixed","Fixed CLPS")+" "+string(cases.networkSize(k));
end
plotManuscriptTrackingHeatmaps(rms,obs,names,labels,ctx.out,"operational_spacecraft_tracking.eps");
end
