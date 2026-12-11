function writeManuscriptContinuousPerformance(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
rows=strings(4,5); i=0;
for d=["LOLA","Synthetic"]
    for f=["Discrete","Continuous"]
        i=i+1; r=perf(perf.DEM==d & perf.Formulation==f,:);
        name=d; if d=="LOLA", name="Full LOLA"; end
        rows(i,:)=[name,f,fmt(r.BestJ,"%.5f"),fmt(r.LolaEvaluatedJ,"%.5f"),fmt(r.MedianRuntimeS,"%.2f")];
    end
end
writeTabular(fullfile(out,"continuous_discrete_performance.tex"),"llrrr", ...
    ["DEM","Formulation","Best $J$","LOLA-evaluated $J$","Runtime (s)"],rows, ...
    "Common full LOLA IOD prior; runtime is median solver time per run. PSO, 50 paired seeds.");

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
