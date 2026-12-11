function writeManuscriptDemPerformance(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
n=height(full); ratio=nan(n,1);
for k=1:n
    if full.optimizer(k)=="SEQUENTIAL", continue; end
    a=sortrows(readtable(fullfile(options.FullStudy,full.name(k),"independent_runs.csv")),"seed");
    b=sortrows(readtable(fullfile(options.SyntheticStudy,syn.name(k),"independent_runs.csv")),"seed");
    if ~isequal(a.seed,b.seed) || height(a)~=s.config.numberOfRuns || ...
            any(a.requestedFE~=s.config.functionEvaluationBudget) || any(b.requestedFE~=s.config.functionEvaluationBudget)
        error("manuscript:DiscreteRuns","Run pairing or budget mismatch: %s",full.name(k));
    end
    ratio(k)=median(a.runtimeSeconds)/median(b.runtimeSeconds);
end
native=table(full.name,full.domain,full.networkSize,full.optimizer,full.objective,syn.objective, ...
    full.objective-syn.objective,ratio,'VariableNames',{'Case','Domain','NetworkSize','Solver','LolaBest','SyntheticBest','DeltaJ','TimeRatio'});
writetable(native,fullfile(out,"dem_performance_comparison.csv"));
verification=fullfile(cs,"native_discrete_verification","full_resolution_verification.xlsx");
if isfile(verification), copyfile(verification,fullfile(out,"native_discrete_verification.xlsx")); end
rows=strings(n,6);
for k=1:n
    rows(k,:)=[domainLabel(native.Domain(k),native.NetworkSize(k)),solverLabel(native.Solver(k)), ...
        fmt(native.LolaBest(k),"%.5f"),fmt(native.SyntheticBest(k),"%.5f"),fmt(native.DeltaJ(k),"%+.5f"),fmt(ratio(k),"%.2f")];
end
writeTabular(fullfile(out,"dem_performance_comparison.tex"),"llrrrr", ...
    ["Domain ($N_s$)","Solver","$J_{\rm LOLA}$","$J_{\rm syn}$","$\Delta J$","Time ratio"],rows, ...
    "Native IOD priors; $\Delta J=J_{\rm LOLA}-J_{\rm syn}$. Time ratio is LOLA/synthetic median solver time. Differences are not terrain-only.");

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
