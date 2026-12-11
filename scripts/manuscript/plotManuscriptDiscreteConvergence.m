function plotManuscriptDiscreteConvergence(ctx,domain,sizes,file)
% Each curve is the median best-so-far objective; shaded area is the run IQR.
fig=figure("Visible","off","Color","w"); clean=onCleanup(@()close(fig));
if numel(sizes)==1, layout=tiledlayout(fig,1,1,"TileSpacing","compact"); height=3.5;
else, layout=tiledlayout(fig,ceil(numel(sizes)/2),2,"TileSpacing","compact"); height=7.0; end
style=publicationPlotStyle(); colors=[style.blueColor;style.orangeColor;style.greenColor];
solvers=["GA","PSO","ABC"]; labels=["GA","PSO","ABCO"];
budget=ctx.study.config.functionEvaluationBudget; swarm=ctx.study.config.populationSize;
fe=(swarm:swarm:budget).'; rows=table();
for n=sizes(:).'
    ax=nexttile(layout); hold(ax,"on"); grid(ax,"on");
    for k=1:3
        c=ctx.full(ctx.full.domain==domain & ctx.full.networkSize==n & ctx.full.optimizer==solvers(k),:);
        if heightTable(c)~=1, error("manuscript:Case","Missing convergence case."); end
        folder=fullfile(ctx.options.FullStudy,c.name);
        runs=sortrows(readtable(fullfile(folder,"independent_runs.csv")),"seed");
        if heightTable(runs)~=ctx.study.config.numberOfRuns, error("manuscript:Runs","Wrong run count."); end
        values=nan(numel(fe),heightTable(runs));
        for j=1:heightTable(runs)
            a=load(fullfile(folder,sprintf("seed_%d",runs.seed(j)),"checkpoint.mat"),"record"); r=a.record;
            [ff,idx]=unique(r.history.fe(:),"last"); h=r.history.bestJ(:); h=h(idx);
            if isempty(ff) || abs(h(end)-runs.objective(j))>1e-8, error("manuscript:History","Invalid terminal incumbent."); end
            if numel(ff)==1, values(fe>=ff(1),j)=h(1);
            else, values(:,j)=interp1(ff,h,min(fe,ff(end)),"previous",NaN); end
        end
        q=prctile(values,[25 50 75],2); keep=all(isfinite(q),2);
        patch(ax,[fe(keep);flipud(fe(keep))],[q(keep,1);flipud(q(keep,3))],.82+.18*colors(k,:),EdgeColor="none",HandleVisibility="off");
        plot(ax,fe,q(:,2),Color=colors(k,:),LineWidth=1.4,DisplayName=labels(k));
        rows=[rows;table(repmat(domain,numel(fe),1),repmat(n,numel(fe),1),repmat(labels(k),numel(fe),1),fe,q(:,1),q(:,2),q(:,3), ...
            'VariableNames',{'Domain','NetworkSize','Solver','FE','Q25','Median','Q75'})];
    end
    title(ax,"$N_s="+string(n)+"$",Interpreter="latex"); xlabel(ax,"Function evaluations"); ylabel(ax,"Negative information gain"); 
    if n==sizes(1), legend(ax,"Location","best"); end
end
exportManuscriptFigure(fig,fullfile(ctx.out,file),7.5,height,true);
writetable(rows,fullfile(ctx.out,replace(file,".eps",".csv")));
end
function n=heightTable(t)
n=size(t,1);
end
