function writeManuscriptNetworkSizes(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
sizes=unique(full.networkSize(full.domain=="global"));
rows=strings(numel(sizes),5);
for k=1:numel(sizes)
    count=sizes(k); subset=full(full.domain=="global" & full.networkSize==count,:);
    vals=nan(1,3); solvers=["GA","PSO","ABC"];
    for j=1:3
        rr=subset(subset.optimizer==solvers(j),:);
        if height(rr)~=1, error("manuscript:Global","Missing global solver case."); end
        vals(j)=rr.objective;
    end
    [~,j]=min(vals); bestCase=subset(subset.optimizer==solvers(j),:);
    rows(k,:)=[string(count),fmt(vals(1),"%.5f"),fmt(vals(2),"%.5f"),fmt(vals(3),"%.5f"),fmt(100*bestCase.fractionRandomNoBetter,"%.1f")];
end
writeTabular(fullfile(out,"global_network_sizes_table.tex"),"rrrrr", ...
    ["$N_s$","GA","PSO","ABCO","Random no better (\%)"],rows,"Best objective by solver; random comparison uses the solver with the lowest objective.");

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
