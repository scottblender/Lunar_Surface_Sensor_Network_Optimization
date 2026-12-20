function tests=testConferenceReconstruction
% Full production IOD calibration twice. Run separately from the fast suite.
tests=functiontests(localfunctions);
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
[lat,lon]=digitalElevationModel.buildCandidateSensorGrid(deg2rad([-90 -75]),[0 2*pi],15,1737.4);
ix=[1;(100:100:1000).']; xy=[lat(ix) lon(ix)];
cfg=productionDatabaseConfiguration(file,model,r);
cfg.outputFile=""; cfg.chunking.enabled=false;
cfg.chunking.useParallel=false; cfg.chunking.jacobianStorage="full";
cfg.study.objectiveModes=["information","coverage"];
cfg.candidateFilter.enabled=false;
cfg.candidates.customLatitudesRad=xy(:,1);
cfg.candidates.customLongitudesRad=xy(:,2);
db=optimization.buildOptimizationDatabase(dem,cfg);
writeConferenceCases(r,xy,db);
% The original ten-sensor polar information winner carries a different
% archived coverage value. Table 7 must use the common-model coverage.
[~,p]=findConferenceStudies(r); summary=p.studySummaryFiles(4,1);
studyState=p.studies{4,1};
expected=studyState.runStates{1}.bestCoverageScore;
studyState.runStates{1}.bestCoverageScore=expected+1;
save(summary,"studyState");
out=fullfile(r,"review");
report=runConferenceFiguresAndTables(out,ResultsDirectory=r,SyntheticDem=file,TablesOnly=true);
verifyTrue(t,startsWith(report.databaseSource,"Reconstructed"));
verifyFalse(t,isfile(fullfile(r,"optimization_database.mat")));
verifySize(t,report.tables,[7 1]);
verifyTrue(t,isfile(fullfile(out,"Table07.tex")));
verifyEqual(t,report.comparison{1,2:3},[84794 3110]);
verifyEqual(t,report.comparison{3,3},expected,AbsTol=1e-6);
verifyEqual(t,report.polarScores.DeltaCoverage(4),-1,AbsTol=1e-6);
verifyTrue(t,isfile(fullfile(out,"polar_score_comparison.csv")));
end
