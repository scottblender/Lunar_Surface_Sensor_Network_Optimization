function writeManuscriptFixedClps(ctx)
out=ctx.out; full=ctx.full; syn=ctx.syn; s=ctx.study; perf=ctx.perf; best=ctx.best; anchors=ctx.anchors; options=ctx.options; cs=options.ContinuousStudy;
stages=readtable(fullfile(options.FullStudy,"sequential_stages.csv"),TextType="string");
anchors=readtable(fullfile(options.FullStudy,"active_clps_anchors.csv"),TextType="string");
[ok,idx]=ismember(stages.SiteId,anchors.SiteId);
if ~all(ok), error("manuscript:Sites","Unknown sequential site ID."); end
rows=strings(height(stages),5);
for k=1:height(stages)
    rows(k,:)=[string(stages.Stage(k)),anchors.Mission(idx(k)),fmt(anchors.LatitudeDeg(idx(k)),"%.3f"), ...
        fmt(wrap(anchors.LongitudeDeg(idx(k))),"%.3f"),fmt(stages.Objective(k),"%.5f")];
end
writeTabular(fullfile(out,"clps_fixed_selection_table.tex"),"rlrrr", ...
    ["Stage","CLPS site","Lat. (deg)","Lon. (deg)","$J$"],rows,"Full LOLA DEM. East-positive longitudes.");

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
