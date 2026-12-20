function conferencePerformancePlots(south,polar,mc,gains,dem,out)
n=[3 5 7 10]; c=journalColors(); colors=[c;.52 .30 .62];
[fig,L]=journalFigure(1,2,7.2,2.8); L.TileSpacing="compact"; L.Padding="compact";
labels=["(a) Information cost, -I","(b) Coverage cost, -C"];
for j=1:2
    ax=nexttile(L); hold(ax,"on"); h=gobjects(1,4);
    for k=1:4
        [fe,m,s]=aggregateConvergence(south.studies{k,j},20);
        b=fill(ax,[fe;flipud(fe)],[m-s;flipud(m+s)],.76+.24*colors(k,:),EdgeColor="none");
        uistack(b,"bottom");
        h(k)=plot(ax,fe,m,Color=colors(k,:),LineWidth=1.45);
    end
    title(ax,labels(j)); xlabel(ax,"Function evaluations");
    xticks(ax,0:4000:12000); xlim(ax,[0 12000]); xtickangle(ax,0); journalAxes(ax);
    if j==1
        lg=legend(ax,h,compose("N_s = %d",n(:)),Orientation="horizontal",Box="off",FontSize=10);
        lg.Layout.Tile="north";
    end
end
aasExport(fig,out,"09");
plotConferenceGains(gains,out);
polarMaps(south,dem,n,out);
randomNetworks(mc,n,c,out);
locations(south,polar,dem,c,out);
scores(south,polar,n,c,out);
end

function polarMaps(s,dem,n,out)
% Four common columns avoid re-reading two separate 2-by-2 keys.
fig=figure(Visible="off",Units="inches",Position=[1 1 8.35 4.95],Color="w");
for j=1:2
    for k=1:4
        a=s.studies{k,j}; b=a.runStates{a.overallBestRunIndex};
        f=binNetworkSelectionFrequency(a.runStates,s.database,-90:10:0,0:30:360);
        xy=[rad2deg(b.bestSensorLatitudesRad(:)),mod(rad2deg(b.bestSensorLongitudesRad(:)),360)];
        ax=axes(fig,Units="normalized",Position=[.055+(k-1)*.237 .556-.383*(j-1) .220 .356]);
        journalPolarPanel(ax,dem,f,xy,"south");
        set(findall(ax,Type="text"),FontSize=8.8);
        xlim(ax,[-1.44 1.44]);
        if j==1, text(ax,0,1.47,sprintf("N_s = %d",n(k)),HorizontalAlignment="center",Clipping="off",FontName="Arial",FontSize=12); end
    end
end
rows=["Information","Coverage"];
for j=1:2
    textAx=axes(fig,Units="normalized",Position=[.002 .562-.383*(j-1) .05 .345],Visible="off");
    text(textAx,.5,.5,rows(j),Rotation=90,HorizontalAlignment="center", ...
        VerticalAlignment="middle",FontName="Arial",FontSize=11);
end
journalPolarKey(fig); aasExport(fig,out,"11",true);
end

function randomNetworks(mc,n,c,out)
[fig,L]=journalFigure(1,2,7.2,2.85); L.Padding="compact"; L.TileSpacing="compact";
labels=["(a) Information cost, -I","(b) Coverage cost, -C"];
for j=1:2
    ax=nexttile(L); hold(ax,"on");
    vals=mc.values(:,:,j);
    b=boxchart(ax,vals,BoxFaceColor=.80+.20*c(1,:),BoxFaceAlpha=1, ...
        MarkerColor=[.45 .45 .45],MarkerStyle=".",MarkerSize=2,LineWidth=.85);
    for k=1:4
        g=plot(ax,k+[-.36 .36],repmat(mc.nominal(k,j),1,2),Color=c(2,:),LineWidth=2.1);
    end
    title(ax,labels(j)); xlim(ax,[.4 4.6]); xticks(ax,1:4); xticklabels(ax,string(n));
    journalAxes(ax); xlabel(ax,"Number of sensors, N_s");
    if j==1
        lg=legend(ax,[b(1),g],["Random networks","Best GA network"], ...
            Box="off",Orientation="horizontal",FontSize=10);
        lg.Layout.Tile="north";
    end
end
aasExport(fig,out,"14");
end

function locations(s,p,dem,c,out)
% Equal longitude ranges with independent latitude limits for the narrow polar band.
[fig,L]=journalFigure(2,1,7.2,3.5); L.Padding="compact"; L.TileSpacing="compact";
data={s,p}; top=[0 -75]; lab=["(a) Southern hemisphere","(b) Restricted south-polar band"];
for i=1:2
    ax=nexttile(L); [lon,lat]=meshgrid(0:.5:360,linspace(-90,top(i),181));
    imagesc(ax,[0 360],[-90 top(i)],dem(deg2rad(lat),deg2rad(lon)),[-10 12]);
    axis(ax,"xy"); hold(ax,"on"); colormap(ax,gray(256));
    markers=["o","s"]; h=gobjects(1,2);
    for j=1:2
        a=data{i}.studies{4,j}; b=a.runStates{a.overallBestRunIndex};
        h(j)=scatter(ax,mod(rad2deg(b.bestSensorLongitudesRad),360), ...
            rad2deg(b.bestSensorLatitudesRad),40,c(j,:),markers(j),"filled", ...
            MarkerEdgeColor="w",LineWidth=.75,Clipping="off");
    end
    xlim(ax,[0 360]); ylim(ax,[-90 top(i)]); xticks(ax,0:60:360);
    yticks(ax,linspace(-90,top(i),4)); title(ax,lab(i)); journalAxes(ax);
    if i==1
        xticklabels(ax,[]); cb=colorbar(ax); cb.Layout.Tile="east";
        cb.Label.String="Elevation (km)"; cb.FontSize=10;
        lg=legend(ax,h,["Information","Coverage"],Orientation="horizontal",Box="off",FontSize=10);
        lg.Layout.Tile="north";
    else
        xlabel(ax,"East longitude (deg)");
    end
end
ylabel(L,"Latitude (deg)",FontName="Arial",FontSize=11);
aasExport(fig,out,"15",true);
end

function scores(s,p,n,c,out)
[fig,L]=journalFigure(1,2,7.2,2.7); L.Padding="compact"; L.TileSpacing="compact";
labels=["(a) Information score, I","(b) Coverage, C (epochs)"];
for j=1:2
    ax=nexttile(L); hold(ax,"on");
    h1=plot(ax,n,cellfun(@(a)-a.overallBestObjective,s.studies(:,j)),"-o", ...
        Color=c(1,:),MarkerFaceColor=c(1,:),LineWidth=1.4);
    modes=["information","coverage"];
    polarRows=sortrows(p.scores(p.scores.Objective==modes(j),:),"Sensors");
    assert(isequal(polarRows.Sensors,n(:)),"AAS:PolarPlot","Unexpected polar network sizes.");
    h2=plot(ax,n,-polarRows.CommonCost,"--s", ...
        Color=c(2,:),MarkerFaceColor="w",LineWidth=1.4);
    xticks(ax,n); xlim(ax,[2.6 10.4]); xlabel(ax,"Number of sensors, N_s");
    title(ax,labels(j)); journalAxes(ax);
    if j==1
        lg=legend(ax,[h1 h2],["Southern hemisphere","Restricted south-polar (reevaluated)"], ...
            Orientation="horizontal",FontSize=10,Box="off"); lg.Layout.Tile="north";
    end
end
aasExport(fig,out,"16");
end

% Same common-FE grid and previous-incumbent interpolation as plotProductionResults.
function [fe,meanHistory,stdHistory] = aggregateConvergence(studyState,numberOfRuns)
assert(numel(studyState.runStates) == numberOfRuns, ...
    "Study contains an unexpected number of run states.");
grids = cell(numberOfRuns,1); scores = cell(numberOfRuns,1);
for runIndex = 1:numberOfRuns
    history = studyState.runStates{runIndex}.history;
    grids{runIndex} = double(history.fe(:));
    scores{runIndex} = double(history.bestJ(:));
    assert(~isempty(grids{runIndex}) && numel(grids{runIndex})==numel(scores{runIndex}) && ...
        all(isfinite(grids{runIndex})) && all(isfinite(scores{runIndex})) && ...
        all(diff(grids{runIndex})>0), ...
        "plotProductionResults:History","Run %d has an invalid FE history.",runIndex);
end
% Step interpolation preserves best-so-far histories; never extrapolate beyond
% any run's measured interval or invent improvements between checkpoints.
first = max(cellfun(@(x)x(1),grids));
last = min(cellfun(@(x)x(end),grids));
assert(first<=last,"plotProductionResults:HistoryOverlap", ...
    "The run histories have no common FE interval.");
fe = unique(vertcat(grids{:}));
fe = fe(fe>=first & fe<=last);
allHistories = zeros(numel(fe),numberOfRuns);
for runIndex = 1:numberOfRuns
    if numel(grids{runIndex})==1
        allHistories(:,runIndex) = scores{runIndex};
    else
        allHistories(:,runIndex) = interp1(grids{runIndex},scores{runIndex},fe,"previous");
    end
end
meanHistory = mean(allHistories,2);
stdHistory = std(allHistories,0,2);
end
