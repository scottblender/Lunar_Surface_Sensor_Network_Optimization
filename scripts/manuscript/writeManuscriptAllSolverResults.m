function writeManuscriptAllSolverResults(ctx)
out=ctx.out; data=table();
for k=1:height(ctx.full)
    c=ctx.full(k,:); med=NaN; iqrJ=NaN; sec=NaN; count=1;
    if c.optimizer~="SEQUENTIAL"
        t=readtable(fullfile(ctx.options.FullStudy,c.name,"independent_runs.csv"));
        q=prctile(t.objective,[25 50 75]); med=q(2); iqrJ=q(3)-q(1); sec=median(t.runtimeSeconds); count=height(t);
    end
    data=[data;table(c.name,c.domain,c.networkSize,c.optimizer,count,c.objective,med,iqrJ,sec,c.numberRandomStrictlyBetter, ...
        'VariableNames',{'Case','Domain','Size','Solver','Runs','BestJ','MedianJ','IQRJ','MedianTimeS','RandomBetter'})];
end
writetable(data,fullfile(out,"all_discrete_solver_results.csv"));
fid=fopen(fullfile(out,"all_discrete_solver_results.tex"),"w"); if fid<0, error("journal:Table","Cannot write table."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{llrrrrrr}","\toprule","Domain & Solver & $N_s$ & Best $J$ & Median $J$ & IQR & Time (s) & MC better \\","\midrule");
for k=1:height(data)
    r=data(k,:); domain=shortDomain(r.Domain); solver=shortSolver(r.Solver);
    fprintf(fid,"%s\n",join([domain,solver,string(r.Size),num(r.BestJ,"%.4f"),num(r.MedianJ,"%.4f"),num(r.IQRJ,"%.4f"),num(r.MedianTimeS,"%.1f"),string(r.RandomBetter)]," & ")+" \\");
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}","\par\smallskip{\footnotesize MC better: number of size-matched global random networks (of 1,000) with strictly lower objective. Time is median solver runtime. Sequential selection is deterministic.}");
end
function s=shortDomain(s)
if s=="clps_fixed", s="Fixed"; elseif s=="clps", s="CLPS"; else, s="Global"; end
end
function s=shortSolver(s)
if s=="SEQUENTIAL", s="Seq."; elseif s=="ABC", s="ABCO"; end
end
function s=num(x,format)
if isfinite(x), s=string(sprintf(format,x)); else, s="--"; end
end
