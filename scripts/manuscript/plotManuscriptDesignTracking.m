function plotManuscriptDesignTracking(ctx)
% Saved EKF histories only; use objective-minimizing networks for all domains/sizes.
cases=ctx.best; nr=height(cases); names=strings(1,nr); rms=[]; observable=[];
for k=1:nr
    a=load(fullfile(ctx.options.FullStudy,cases.name(k),"ekf_validation.mat"),"validation"); v=a.validation;
    rms(:,k)=1000*v.rmsPositionErrorKm(:);
    available=reshape(v.measurementAvailable,cases.networkSize(k),numel(v.times),[]);
    observable(:,k)=100*reshape(mean(any(available,1),2),[],1);
    names(k)=replace(cases.domain(k),"clps_fixed","Fixed CLPS")+" "+string(cases.networkSize(k));
end
plotManuscriptTrackingHeatmaps(rms,observable,"RSO "+string(1:size(rms,1)),names,ctx.out,"design_rso_tracking_performance.eps");
end
