function writeManuscriptDomainComparison(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
three=full(full.networkSize==3,:);
rows=strings(height(three),4);
for k=1:height(three)
    rows(k,:)=[domainLabel(three.domain(k),3),solverLabel(three.optimizer(k)),fmt(three.objective(k),"%.5f"), ...
        fmt(100*three.fractionRandomNoBetter(k),"%.1f")];
end
writeTabular(fullfile(out,"geographic_domain_comparison_table.tex"),"llrr", ...
    ["Domain ($N_s$)","Solver","Best $J$","Random no better (\%)"],rows,"Full LOLA DEM; random reference is global.");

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
