function writeManuscriptThreeDemScores(ctx)
% Re-evaluate the best networks of each original discrete domain on all 3 terrains.
% Use the common full-LOLA IOD prior and identical physical coordinates.
a=load(ctx.study.config.masterDatabaseFile,"database"); db=a.database;
paths=[ctx.options.SyntheticDem,ctx.options.UpscaledDem,ctx.options.FullDem];
models=cell(1,3); for j=1:3, [models{j},~]=digitalElevationModel.loadTriaxialLunarDem(paths(j)); end
sources=[ctx.options.SyntheticStudy,ctx.options.FullStudy]; summaries={ctx.syn,ctx.full};
names=["Synthetic","Full LOLA"]; domains=["clps_fixed","clps","global"]; labels=["Fixed CLPS","100-km CLPS","Global"];
data=table();
for k=1:2
    for d=1:3
        t=summaries{k}; t=t(t.domain==domains(d) & t.networkSize==3,:);
        [~,i]=min(t.objective); bestCase=t(i,:);
        selected=readtable(fullfile(sources(k),bestCase.name,"selected_network.csv"));
        xy=deg2rad([selected.LatitudeDeg mod(selected.LongitudeDeg,360)]); z=reshape(xy.',1,[]);
        score=zeros(1,3); for j=1:3, score(j)=optimization.continuousInformationObjective(z,db,models{j}); end
        data=[data;table(names(k),labels(d),bestCase.name,score(1),score(2),score(3), ...
            'VariableNames',{'SelectedUsing','Domain','Case','OriginalSyntheticJ','RevisedSyntheticJ','FullLolaJ'})];
    end
end
writetable(data,fullfile(ctx.out,"three_dem_common_site_scores.csv"));
fid=fopen(fullfile(ctx.out,"three_dem_common_site_scores.tex"),"w"); if fid<0, error("manuscript:Write","Cannot write table."); end
clean=onCleanup(@()fclose(fid));
fprintf(fid,"%s\n","\begin{tabular}{llrrr}","\toprule","Selected using & Domain & Synthetic $J$ & Revised $J$ & LOLA $J$ \\","\midrule");
for k=1:height(data)
    fprintf(fid,"%s\n",sprintf("%s & %s & %.5f & %.5f & %.5f",data.SelectedUsing(k),data.Domain(k),data.OriginalSyntheticJ(k),data.RevisedSyntheticJ(k),data.FullLolaJ(k))+" \\");
end
fprintf(fid,"%s\n","\bottomrule","\end{tabular}","\par\smallskip{\footnotesize Identical physical networks and full LOLA IOD prior for all evaluations. The revised synthetic DEM is not independently optimized.}");
end
