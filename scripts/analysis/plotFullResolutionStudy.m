function plots=plotFullResolutionStudy(fullDirectory,syntheticDirectory,options)
% Compare saved best-so-far histories and final locations, without rerunning.
arguments
    fullDirectory (1,1) string = "results/paper_study_full_resolution"
    syntheticDirectory (1,1) string = "results/paper_study_global_25_100_no_surrogate"
    options.OutputDirectory (1,1) string = ""
    options.MakePlots (1,1) logical = true
end
out=options.OutputDirectory;
if out=="", out=fullfile(fullDirectory,"verification"); end
folders=[syntheticDirectory fullDirectory]; studies=cell(1,2);
for d=1:2
    saved=load(fullfile(folders(d),"study.mat"),"study"); studies{d}=saved.study;
    if studies{d}.status~="complete", error("fullPlots:Incomplete","Use completed studies."); end
end
plan=studies{1}.casePlan;
if ~isequal(plan,studies{2}.casePlan)
    error("fullPlots:Plan","Study case plans differ.");
end
curves=cell(height(plan),2); locations=curves; selected=curves;
for k=1:height(plan)
    for d=1:2
        s=studies{d}; c=s.cases{k}; folder=fullfile(folders(d),c.name);
        best=readtable(fullfile(folder,"selected_network.csv"));
        selected{k,d}=[best.LatitudeDeg best.LongitudeDeg];
        locations{k,d}=zeros(0,2);
        if plan.Optimizer(k)=="SEQUENTIAL", continue; end
        saved=load(fullfile(folder,"domain_manifest.mat"),"database");
        candidates=saved.database.candidates;
        budget=s.config.functionEvaluationBudget;
        % Common FE samples, using only the last observed best at each FE.
        % An early-stopped run retains its terminal incumbent.
        fe=unique(round(linspace(1,budget,min(budget,501))));
        values=nan(numel(fe),numel(c.runObjectives));
        for j=1:numel(c.runObjectives)
            saved=load(fullfile(folder,sprintf("seed_%d",s.config.baseSeed+j-1),"checkpoint.mat"),"record");
            r=saved.record; f=r.history.fe(:); h=r.history.bestJ(:);
            [f,ix]=unique(f,"last"); h=h(ix);
            if numel(f)==1
                values(fe>=f(1),j)=h(1);
            else
                values(:,j)=interp1(f,h,min(fe(:),f(end)),"previous",NaN);
            end
            ids=r.ids(:);
            lat=candidates.latitudesRad(ids); lon=candidates.longitudesRad(ids);
            locations{k,d}=[locations{k,d};rad2deg(lat(:)) mod(rad2deg(lon(:)),360)]; %#ok<AGROW>
        end
        q=prctile(values,[25 50 75],2);
        curves{k,d}=table(fe(:),q(:,1),q(:,2),q(:,3),sum(isfinite(values),2), ...
            'VariableNames',{'FE','Q25','Median','Q75','AvailableRuns'});
    end
end
files=strings(0,1);
if options.MakePlots
    if ~isfolder(out), mkdir(out); end
    [dem,~]=digitalElevationModel.loadTriaxialLunarDem(studies{2}.config.ekf.demFile);
    groups=unique(plan(:,["Domain","NetworkSize"]),"rows","stable");
    for g=1:height(groups)
        rows=find(plan.Domain==groups.Domain(g) & plan.NetworkSize==groups.NetworkSize(g));
        stem=groups.Domain(g)+"_n"+string(groups.NetworkSize(g));
        if groups.Domain(g)~="clps_fixed"
            file=fullfile(out,"convergence_"+stem+".eps");
            plotCurves(curves(rows,:),plan.Optimizer(rows),file);
            files(end+1:end+2,1)=[file;replace(file,".eps",".pdf")]; %#ok<AGROW>
        end
        file=fullfile(out,"polar_locations_"+stem+".eps");
        plotLocations(dem,locations(rows,:),selected(rows,:),plan.Optimizer(rows),file);
        files(end+1:end+2,1)=[file;replace(file,".eps",".pdf")]; %#ok<AGROW>
    end
end
plots=struct("plan",plan,"curves",{curves},"locations",{locations},"selected",{selected},"files",files);
end

function plotCurves(curves,solvers,file)
colors=[.09 .36 .68;.79 .28 .12]; n=numel(solvers);
width=7; height=3.1;
fig=figure("Visible","off","Color","w"); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,1,n,"TileSpacing","loose","Padding","loose");
for k=1:n
    ax=nexttile(layout); hold(ax,"on"); handles=gobjects(2,1);
    for d=1:2
        t=curves{k,d}; keep=isfinite(t.Median); t=t(keep,:);
        patch(ax,[t.FE;flipud(t.FE)],[t.Q25;flipud(t.Q75)],.83+.17*colors(d,:), ...
            "EdgeColor","none","HandleVisibility","off");
    end
    for d=1:2
        t=curves{k,d}; styles=["--","-"];
        handles(d)=plot(ax,t.FE,t.Median,styles(d),"Color",colors(d,:),"LineWidth",1.4);
    end
    title(ax,solvers(k)); xlabel(ax,"Function evaluations");
    if k==1, ylabel(ax,"Negative information gain"); end
    grid(ax,"on"); set(ax,"FontSize",8,"FontName","Arial");
end
lg=legend(handles,["Synthetic median (IQR band)","Full median (IQR band)"],"NumColumns",2,"Box","off");
lg.Layout.Tile="south";
setappdata(fig,"ManuscriptTypographyFinalized",true);
exportManuscriptFigure(fig,file,width,height,true);
end

function plotLocations(dem,locations,selected,solvers,file)
colors=[.09 .36 .68;.79 .28 .12]; pale=.65+.35*colors; markers=["o","^"];
style=publicationPlotStyle(); style.axisFontSize=8; n=numel(solvers);
fig=figure("Visible","off","Color","w"); cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
layout=tiledlayout(fig,2,n,"TileSpacing","loose","Padding","loose");
handles=gobjects(4,1);
for h=1:2
    north=h==2; hemisphere="south"; edges=-90:10:0;
    if north, hemisphere="north"; edges=0:10:90; end
    for k=1:n
        ax=nexttile(layout);
        plotPolarSelectionMap(ax,zeros(9,12),edges,0:30:360,dem,style,hemisphere);
        labels=findall(ax,"Type","text");
        for label=labels.'
            if endsWith(string(label.String),["N","S"]), delete(label); end
        end
        xlim(ax,[-1.24 1.24]); ylim(ax,[-1.24 1.24]);
        for d=1:2
            [x,y]=project(locations{k,d},north);
            handles(d)=scatter3(ax,x,y,4*ones(size(x)),9,pale(d,:),markers(d), ...
                "filled","MarkerEdgeColor","none");
        end
        for d=1:2
            [x,y]=project(selected{k,d},north);
            handles(d+2)=scatter3(ax,x,y,(5+d)*ones(size(x)),85-30*(d-1),colors(d,:),markers(d), ...
                "MarkerFaceColor","none","LineWidth",1.2);
        end
        title(ax,solvers(k)+" | "+hemisphere,"FontSize",9,"FontWeight","normal");
    end
end
names=["Synthetic runs","Full runs","Synthetic best","Full best"];
keep=1:4; if all(solvers=="SEQUENTIAL"), keep=3:4; end
lg=legend(handles(keep),names(keep),"NumColumns",2,"Box","off"); lg.Layout.Tile="south";
setappdata(fig,"ManuscriptTypographyFinalized",true);
exportManuscriptFigure(fig,file,min(7,2.5*n+1),5.8,true);
end

function [x,y]=project(locations,north)
keep=(locations(:,1)>=0)==north;
r=(90-abs(locations(keep,1)))/90;
x=r.*sind(locations(keep,2)); y=r.*cosd(locations(keep,2));
end
