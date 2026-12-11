function plotManuscriptDiminishingReturns(ctx)
r=sortrows(ctx.best(ctx.best.domain=="global",:),"networkSize");
n=r.networkSize; I=-r.objective; C=r.coverageScore;
deltaI=diff(I)./diff(n); deltaC=diff(C)./diff(n);
[fig,L]=journalFigure(2,2,6.5,4.6); clean=onCleanup(@()close(fig)); c=journalColors();
ax=nexttile(L); plot(ax,1:numel(n),I,"-o",Color=c(1,:),LineWidth=1.35,MarkerFaceColor=c(1,:),MarkerSize=4); ylabel(ax,"Information score, I"); ticks(ax,n);
ax=nexttile(L); plot(ax,1:numel(n),C,"-s",Color=c(3,:),LineWidth=1.35,MarkerFaceColor=c(3,:),MarkerSize=4); ylabel(ax,"Mean observable epochs"); ticks(ax,n);
ax=nexttile(L); bar(ax,deltaI,.65,FaceColor=c(1,:),EdgeColor="none"); ylabel(ax,"\DeltaI / \DeltaN_s"); transitions(ax,n);
ax=nexttile(L); bar(ax,deltaC,.65,FaceColor=c(3,:),EdgeColor="none"); ylabel(ax,"\DeltaC / \DeltaN_s"); transitions(ax,n);
exportJournalFigure(fig,fullfile(ctx.out,"global_diminishing_returns.eps"));
writetable(table(n(1:end-1),n(2:end),deltaI,deltaC,'VariableNames',{'FromN','ToN','InformationGainPerSensor','CoverageGainPerSensor'}),fullfile(ctx.out,"global_diminishing_returns.csv"));
end
function ticks(ax,n)
xticks(ax,1:numel(n)); xticklabels(ax,string(n)); xlim(ax,[.7 numel(n)+.3]); xlabel(ax,"Number of observers, N_s"); journalAxes(ax);
end
function transitions(ax,n)
xticks(ax,1:numel(n)-1); xticklabels(ax,string(n(1:end-1))+"-"+string(n(2:end))); xtickangle(ax,0); xlabel(ax,"Network-size transition"); journalAxes(ax);
end
