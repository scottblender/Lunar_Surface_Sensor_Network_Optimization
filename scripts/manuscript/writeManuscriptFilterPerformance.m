function writeManuscriptFilterPerformance(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
rows=strings(height(best),7);
for k=1:height(best)
    a=load(fullfile(ctx.options.FullStudy,best.name(k),"ekf_validation.mat"),"validation");
    v=a.validation; epochs=numel(v.times); nrso=numel(v.rmsPositionErrorKm);
    obs=reshape(any(reshape(v.measurementAvailable,best.networkSize(k),epochs,nrso),1),epochs,nrso);
    coverage=100*mean(obs,"all");
    rows(k,:)=[domainLabel(best.domain(k),best.networkSize(k)),solverLabel(best.optimizer(k)), ...
        fmt(coverage,"%.1f"),fmt(1000*best.meanRmsPositionErrorKm(k),"%.2f"), ...
        fmt(1e6*best.meanRmsVelocityErrorKmS(k),"%.3f"),fmt(1000*best.meanPositionThreeSigmaKm(k),"%.2f"), ...
        fmt(1e6*best.meanVelocityThreeSigmaKmS(k),"%.3f")];
end
writeTabular(fullfile(out,"postprocessed_performance_table.tex"),"llrrrrr", ...
    ["Domain ($N_s$)","Solver","Obs. (\%)","\shortstack{Pos. RMSE\\(m)}","\shortstack{Vel. RMSE\\(mm/s)}","\shortstack{Pos. $3\sigma$\\(m)}","\shortstack{Vel. $3\sigma$\\(mm/s)}"], ...
    rows,"Full LOLA DEM; minimum-objective network in each domain and size. Obs. is the fraction of observable epochs averaged over all design RSOs.");

end

function writeTabular(file,columns,headers,rows,note)
fid=fopen(file,"w"); if fid<0, error("manuscript:Write","Cannot write %s",file); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{"+columns+"}","\toprule",join(headers," & ")+" \\","\midrule");
for k=1:size(rows,1), fprintf(fid,"%s\n",join(rows(k,:)," & ")+" \\"); end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}");
if note~="", fprintf(fid,"%s\n","\par\smallskip{\footnotesize "+note+"}"); end
end
function s=domainLabel(domain,n)
switch domain
    case "clps_fixed", s="Fixed CLPS";
    case "clps", s="100-km CLPS";
    case "global", s="Global";
    otherwise, error("manuscript:Domain","Unknown domain %s",domain);
end
s=s+" ("+string(n)+")";
end
function s=solverLabel(s)
if s=="ABC", s="ABCO"; elseif s=="SEQUENTIAL", s="Sequential"; end
end
function s=fmt(x,format)
if isfinite(x), s=string(sprintf(format,x)); else, s="\textemdash"; end
end
function x=wrap(x)
x=mod(x+180,360)-180;
end