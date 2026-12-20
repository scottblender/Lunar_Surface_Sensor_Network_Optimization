function tests=testConferenceOutputs
tests=functiontests(localfunctions);
end

function testConferenceTablesAndGains(t)
root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
old=path; t.addTeardown(@()path(old));
addpath(fullfile(root,"archive","scripts","manuscript"),"-end");
out=string(tempname); mkdir(out); t.addTeardown(@()rmdir(out,"s"));
% Synthetic fixture only. No local study or journal results are required.
c.outputDirectory=out;
c.configuration=struct("networkSizes",[3 5 7 10],"objectiveModes",["information","coverage"], ...
    "numberOfRuns",20,"populationSize",60,"functionEvaluationBudget",12000,"baseSeed",1000);
c.database.meta.numberOfObjects=20;
c.database.prior.initialCovariance=eye(6);
c.database.iod.calibration=struct("diagnostics",struct("numberOfSuccessfulSamples",500, ...
    "numberOfRequestedSamples",500),"outputStepSeconds",10,"desiredObservationCount",15);
v=[-10 -100;-14 -130;-16 -140;-17.5 -143];
c.studies=cell(4,2);
for k=1:8
    c.studies{k}=struct("overallBestObjective",v(k),"bestObjectives",v(k)+(0:19)'/100);
end
a=buildManuscriptTables(c,struct());
g=conferenceGains(a.networkSummary);
verifyEqual(t,g.InformationPerSensor,[2;1;.5]);
verifyEqual(t,g.CoveragePerSensor,[15;5;1]);
verifyError(t,@()conferenceGains(a.networkSummary(2:end,:)),"AAS:Sizes");
cmp=table("Metric "+string((1:6).'),(1:6).',(7:12).',VariableNames=["Quantity","South","Polar"]);
B=writeConferenceTables(a,cmp,out);
verifySize(t,B,[7 1]);
for k=1:7
    txt=string(fileread(fullfile(out,compose("Table%02d.tex",k))));
    verifyEqual(t,strtrim(txt),strtrim(B(k)));
    verifyTrue(t,contains(txt,"\begin{table}") && contains(txt,"\end{table}"));
    verifyFalse(t,contains(txt,"<missing>"));
end
verifyTrue(t,contains(B(4),"40\%"));
verifyTrue(t,contains(B(5),"12000/run") && contains(B(5),"1000--1019"));
verifyTrue(t,contains(B(6),"-17.5000"));
plotConferenceGains(g,out);
verifyTrue(t,isfile(fullfile(out,"AAS10.eps")));
im=imread(fullfile(out,"review_png","AAS10.png"));
verifyGreaterThan(t,std(double(im(:))),1);
end

function testArchivedSummariesWithoutDatabase(t)
% Tiny flat DEM and invented polar sites. Preserve distinct index spaces.
r=string(tempname); mkdir(r); t.addTeardown(@()rmdir(r,"s"));
verifyError(t,@()findConferenceStudies(r),"AAS:MissingSummaries");
xy=deg2rad([(-89:-79).' (0:30:300).']);
writeCases(r,xy,[]);
[s,p]=findConferenceStudies(r);
verifySize(t,s.studies,[4 2]); verifySize(t,p.studies,[4 2]);
verifyEqual(t,conferenceWinningSites(s,p),xy);
p.studies{1}.runStates{1}.bestSensorLongitudesRad(1)=2;
verifyError(t,@()conferenceWinningSites(s,p),"AAS:SiteConflict");
verifyError(t,@()runConferenceFiguresAndTables(ResultsDirectory=r, ...
    TablesOnly=true,DatabaseFile=fullfile(r,"absent.mat")),"AAS:MissingInput");
end

function testSelectedSiteReconstruction(t)
% Calculate reference scores directly on a small independent grid and then
% run the entire tables workflow from archived coordinates alone.
r=string(tempname); mkdir(r); t.addTeardown(@()rmdir(r,"s"));
old=rng; t.addTeardown(@()rng(old));
file=fullfile(r,"synthetic.mat");
DEM=griddedInterpolant({deg2rad((-90:90).'),deg2rad((0:360).')}, ...
    zeros(181,361),"linear","nearest");
save(file,"DEM","-v7.3");
[dem,model]=digitalElevationModel.loadTriaxialLunarDem(file,1737.4,24,48);
xy=deg2rad([(-89:-79).' (0:30:300).']);
cfg=productionDatabaseConfiguration(file,model,r);
cfg.outputFile=""; cfg.chunking.enabled=false;
cfg.chunking.useParallel=false; cfg.chunking.jacobianStorage="full";
cfg.study.objectiveModes=["information","coverage"];
cfg.candidateFilter.enabled=false;
cfg.candidates.customLatitudesRad=xy(:,1);
cfg.candidates.customLongitudesRad=xy(:,2);
db=optimization.buildOptimizationDatabase(dem,cfg);
writeCases(r,xy,db);
out=fullfile(r,"review");
report=runConferenceFiguresAndTables(out,ResultsDirectory=r,SyntheticDem=file,TablesOnly=true);
verifyTrue(t,startsWith(report.databaseSource,"Reconstructed"));
verifyFalse(t,isfile(fullfile(r,"optimization_database.mat")));
verifySize(t,report.tables,[7 1]);
verifyTrue(t,isfile(fullfile(out,"Table07.tex")));
verifyEqual(t,report.comparison{1,2:3},[84794 3110]);
end

function writeCases(root,xy,db)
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
            dirName=fullfile(root,"archive","optimization_runs",mode+"_"+n+"_"+dates(d)+"_010203");
            mkdir(dirName); studyState=s; %#ok<NASGU>
            save(fullfile(dirName,"study_summary.mat"),"studyState");
        end
    end
end
end
