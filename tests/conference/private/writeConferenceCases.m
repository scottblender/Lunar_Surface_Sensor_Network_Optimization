function writeConferenceCases(root,xy,db)
sizes=[3 5 7 10]; modes=["information","coverage"];
dates=["20260918","20260915"]; counts=[84794 3110]; budgets=[12000 6000];
for d=1:2
    for n=sizes
        ids=(1:n).'+d-1;
        b.numberOfCandidates=counts(d);
        b.bestSensorLatitudesRad=xy(ids,1);
        b.bestSensorLongitudesRad=xy(ids,2);
        if ~isempty(db)
            [~,v]=optimization.networkObjective(ids,db,"information");
            b.bestInformationScore=v.informationScore;
            b.bestCoverageScore=v.coverageScore;
        else
            b.bestInformationScore=n; b.bestCoverageScore=2*n;
        end
        for mode=modes
            s.config=struct("networkSize",n,"objectiveMode",mode,"optimizer","GA", ...
                "functionEvaluationBudget",budgets(d),"populationSize",60,"baseSeed",1000);
            s.overallBestSensorIndices=100*(1:n).';
            s.overallBestRunIndex=1;
            s.overallBestObjective=-b.bestInformationScore;
            if mode=="coverage", s.overallBestObjective=-b.bestCoverageScore; end
            s.bestObjectives=repmat(s.overallBestObjective,20,1);
            s.runStates=repmat({b},20,1);
            archive="optimization_runs_archive_20260918"; stamp="210000";
            if d==2
                stamp="130000";
                if n==3 && mode=="coverage"
                    archive="optimization_runs_archive_20260915"; stamp="121933";
                end
            end
            name="ga_"+mode+"_n"+n+"_"+dates(d)+"_"+stamp;
            dirName=fullfile(root,"archive",archive,name);
            mkdir(dirName); studyState=s; %#ok<NASGU>
            save(fullfile(dirName,"study_summary.mat"),"studyState");
        end
    end
end
end
