function plotManuscriptDomainLocations(ctx)
best=ctx.best; folder=ctx.options.FullStudy; anchors=ctx.anchors; out=ctx.out;
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(ctx.options.FullDem);
fig=figure("Visible","off","Color","w","Position",[100 100 1040 390]); clean=onCleanup(@()close(fig));
layout=tiledlayout(fig,1,3,"TileSpacing","compact","Padding","compact");
[lon,lat]=meshgrid(-180:2:180,-90:2:90);
z=dem(deg2rad(lat),mod(deg2rad(lon),2*pi));
rows=best(best.networkSize==3,:);
for k=1:height(rows)
    ax=nexttile(layout); imagesc(ax,[-180 180],[-90 90],z); axis(ax,"xy"); hold(ax,"on"); colormap(ax,gray);
    c=readtable(fullfile(folder,rows.name(k),"selected_network.csv"));
    scatter(ax,wrap(anchors.LongitudeDeg),anchors.LatitudeDeg,20,"w","o","LineWidth",1);
    scatter(ax,wrap(c.LongitudeDeg),c.LatitudeDeg,45,[.9 .25 .13],"filled","MarkerEdgeColor","k");
    xlim(ax,[-180 180]); ylim(ax,[-90 90]); xlabel(ax,"Longitude (deg)"); ylabel(ax,"Latitude (deg)");
    title(ax,domainLabel(rows.domain(k),3),"Interpreter","none"); grid(ax,"on");
end
exportManuscriptFigure(fig,fullfile(out,"full_lola_domain_locations.eps"),7.5,3.0,true);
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
