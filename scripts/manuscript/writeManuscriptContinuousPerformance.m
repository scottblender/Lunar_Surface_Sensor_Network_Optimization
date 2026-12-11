function writeManuscriptContinuousPerformance(ctx)
% Read completed PSO runs and saved objective-evaluation timing benchmarks.
out=ctx.out; perf=ctx.perf; cs=ctx.options.ContinuousStudy;
bench=readtable(fullfile(cs,"continuous_gpu_benchmark.csv"),TextType="string");
rows=strings(4,7); i=0;
for d=["LOLA","Synthetic"]
    b=bench(bench.DEM==d,:);
    if height(b)~=1 || any(~isfinite([b.CpuSecondsPerFE,b.GpuSecondsPerFE])) || any([b.CpuSecondsPerFE,b.GpuSecondsPerFE]<=0)
        error("manuscript:Benchmark","Missing or invalid saved continuous objective benchmark for %s.",d);
    end
    for f=["Discrete","Continuous"]
        i=i+1; r=perf(perf.DEM==d & perf.Formulation==f,:);
        name=d; if d=="LOLA", name="Full LOLA"; end
        timing=["\textemdash","\textemdash"];
        if f=="Continuous"
            timing=[fmt(1000*b.CpuSecondsPerFE,"%.3f"),fmt(1000*b.GpuSecondsPerFE,"%.3f")];
        end
        rows(i,:)=[name,f,fmt(r.BestJ,"%.5f"),fmt(r.LolaEvaluatedJ,"%.5f"),fmt(r.MedianRuntimeS,"%.2f"),timing];
    end
end
writeTabular(fullfile(out,"continuous_discrete_performance.tex"),"llrrrrr", ...
    ["DEM","Formulation","Best $J$","\shortstack{LOLA\\$J$}","\shortstack{Runtime\\(s)}","\shortstack{CPU\\(ms/FE)}","\shortstack{GPU\\(ms/FE)}"],rows, ...
    "Common full LOLA IOD prior; runtime is median solver time per run (PSO, 50 paired seeds). CPU and GPU columns report the saved continuous-objective timing benchmark, not solver runtime. Dashes indicate not benchmarked.");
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
