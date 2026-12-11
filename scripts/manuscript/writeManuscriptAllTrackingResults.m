function writeManuscriptAllTrackingResults(ctx)
out=ctx.out; t=ctx.full;
fid=fopen(fullfile(out,"all_discrete_tracking_results.tex"),"w"); if fid<0, error("journal:Table","Cannot write table."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{llrrrrrr}","\toprule","Domain & Solver & $N_s$ & Coverage & \shortstack{Pos. RMSE\\(m)} & \shortstack{Vel. RMSE\\(mm/s)} & \shortstack{Pos. $3\sigma$\\(m)} & \shortstack{Vel. $3\sigma$\\(mm/s)} \\","\midrule");
detail=table();
for k=1:height(t)
    r=t(k,:); d=r.domain; if d=="clps_fixed", d="Fixed"; elseif d=="clps", d="CLPS"; else, d="Global"; end
    solver=r.optimizer; if solver=="SEQUENTIAL", solver="Seq."; elseif solver=="ABC", solver="ABCO"; end
    fprintf(fid,"%s\n",sprintf("%s & %s & %d & %.2f & %.2f & %.3f & %.2f & %.3f",d,solver,r.networkSize,r.coverageScore, ...
        1000*r.meanRmsPositionErrorKm,1e6*r.meanRmsVelocityErrorKmS,1000*r.meanPositionThreeSigmaKm,1e6*r.meanVelocityThreeSigmaKmS)+" \\");
    a=load(fullfile(ctx.options.FullStudy,r.name,"ekf_validation.mat"),"validation"); v=a.validation;
    no=numel(v.rmsPositionErrorKm); obs=reshape(any(reshape(v.measurementAvailable,r.networkSize,numel(v.times),no),1),numel(v.times),no);
    gap=zeros(no,1); for j=1:no
        change=diff([true;obs(:,j);true]); starts=find(change==-1); ends=find(change==1);
        if ~isempty(starts), gap(j)=max(ends-starts)*median(diff(v.times))/60; end
    end
    detail=[detail;table(repmat(r.name,no,1),(1:no).',1000*v.rmsPositionErrorKm(:),1e6*v.rmsVelocityErrorKmS(:), ...
        1000*mean(v.positionThreeSigmaNormsKm,1).',100*mean(obs,1).',gap,v.measurementUpdateCounts(:), ...
        'VariableNames',{'Case','RSO','PositionRmseM','VelocityRmseMmS','PositionThreeSigmaM','ObservableEpochPercent','MaxGapMinutes','MeasurementUpdates'})];
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}");
writetable(detail,fullfile(out,"all_discrete_design_rso_details.csv"));
end
