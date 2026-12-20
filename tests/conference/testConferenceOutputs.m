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
% Invented polar sites. Preserve distinct index spaces.
r=string(tempname); mkdir(r); t.addTeardown(@()rmdir(r,"s"));
verifyError(t,@()findConferenceStudies(r),"AAS:MissingSummaries");
xy=deg2rad([(-89:-79).' (0:30:300).']);
writeConferenceCases(r,xy,[]);
% A conflicting trial has the same GA settings and a later copy time.
folder=fullfile(r,"archive","optimization_runs_archive_20260915");
source=fullfile(folder,"ga_coverage_n3_20260915_121933","study_summary.mat");
trial=fullfile(folder,"ga_coverage_n3_20260915_010007"); mkdir(trial);
a=load(source,"studyState"); studyState=a.studyState;
studyState.bestObjectives(:)=-1; studyState.overallBestObjective=-1;
save(fullfile(trial,"study_summary.mat"),"studyState");
[s,p]=findConferenceStudies(r);
verifyEqual(t,p.studySummaryFiles(1,2),source);
verifyTrue(t,contains(s.studySummaryFiles(1,2),"optimization_runs_archive_20260918"));
verifySize(t,s.studies,[4 2]); verifySize(t,p.studies,[4 2]);
verifyEqual(t,conferenceWinningSites(s,p),xy);
p.studies{1}.runStates{1}.bestSensorLongitudesRad(1)=2;
verifyError(t,@()conferenceWinningSites(s,p),"AAS:SiteConflict");
verifyError(t,@()runConferenceFiguresAndTables(ResultsDirectory=r, ...
    TablesOnly=true,DatabaseFile=fullfile(r,"absent.mat")),"AAS:MissingInput");
end

function testTransferredPolarWinners(t)
% Deliberately different saved and reevaluated metrics. The original
% records must remain intact, including when the model scores differ.
r=string(tempname); mkdir(r); t.addTeardown(@()rmdir(r,"s"));
[lat,lon]=digitalElevationModel.buildCandidateSensorGrid(deg2rad([-90 -75]),[0 2*pi],15,1737.4);
ix=[1;(100:100:1000).']; xy=[lat(ix) lon(ix)];
writeConferenceCases(r,xy,[]);
[~,p]=findConferenceStudies(r);
db.meta=struct("numberOfCandidates",11,"numberOfObjects",2);
db.objective=struct("infeasiblePenalty",1e12,"supportedModes",["information","coverage"]);
db.candidates=struct("latitudesRad",xy(:,1),"longitudesRad",xy(:,2));
db.config=struct(); db.tracking.times=[600;1200];
db.tracking.stateTransitionHistories=repmat(eye(6),1,1,2,2);
db.tracking.processNoiseHistories=zeros(6,6,2,2);
db.tracking.measurementJacobianHistories=zeros(2,3,11,2,2);
db.visibility.filteredAvailability=true(11,2,2);
db.prior.initialCovariances=repmat(eye(6),1,1,2);
db.measurement.covariance=eye(2);
db.estimation.stateScales=ones(6,1); db.estimation.objectWeights=ones(2,1);
scores=conferencePolarScores(p,db,struct());
verifyTrue(t,all(scores.Changed));
verifyEqual(t,scores.SavedCoverage(1),6);
verifyEqual(t,scores.CommonCoverage,2*ones(8,1));
verifyEqual(t,scores.DeltaCoverage(1),-4);
verifyEqual(t,scores.CommonCost(5:8),-2*ones(4,1));
verifyEqual(t,p.studies{1}.overallBestObjective,-3);
p.studies{1}.overallBestObjective=-4;
verifyError(t,@()conferencePolarScores(p,db,struct()),"AAS:PolarArchive");
p.studies{1}.overallBestSensorIndices(1)=2;
verifyError(t,@()conferencePolarScores(p,db,struct()),"AAS:PolarSites");
end
