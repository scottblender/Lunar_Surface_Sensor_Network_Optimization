function report = runConferenceFiguresAndTables(out,opts)
%RUNCONFERENCEFIGURESANDTABLES Rebuild the southern-hemisphere AAS paper.
% setupProject; report = runConferenceFiguresAndTables;
% runConferenceFiguresAndTables("results/aas",TablesOnly=true)
% No GA or Monte Carlo study is launched. Missing database data are reconstructed only for the selected sites.
arguments
    out (1,1) string = ""
    opts.ResultsDirectory (1,1) string = ""
    opts.DatabaseFile (1,1) string = ""
    opts.RestrictedResultsDirectory (1,1) string = ""
    opts.MonteCarloFile (1,1) string = ""
    opts.SyntheticDem (1,1) string = ""
    opts.FullDem (1,1) string = ""
    opts.TablesOnly (1,1) logical = false
end
root = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
oldPath = path; vis = get(groot,"DefaultFigureVisible"); oldRng = rng;
restore = onCleanup(@()restoreState(oldPath,vis,oldRng));
addpath(fullfile(root,"src"),fullfile(root,"scripts","shared"), ...
    fullfile(root,"scripts","manuscript"),fullfile(root,"scripts","database"));
% Keep the original numerical postprocessors available.
for d = ["shared","manuscript","domain_comparison"]
    addpath(fullfile(root,"archive","scripts",d),"-end");
end
set(groot,"DefaultFigureVisible","off");
if out=="", out=fullfile(root,"results","conference_review"); end
r=opts.ResultsDirectory;
if r=="", r=fullfile(root,"results"); end
[south,polar]=findConferenceStudies(r,opts.RestrictedResultsDirectory);
syn=opts.SyntheticDem; fullDem=opts.FullDem;
if syn=="", syn=fullfile(root,"data","Synthetic_Lunar_DEM.mat"); end
if fullDem=="", fullDem=fullfile(root,"data","Full_Resolution_DEM.mat"); end
needed=syn;
if opts.DatabaseFile~="", needed(end+1)=opts.DatabaseFile; end
if ~opts.TablesOnly, needed(end+1)=fullDem; end
if ~all(isfile(needed))
    error("AAS:MissingInput","Missing conference input(s): %s",strjoin(needed(~isfile(needed)),", "));
end
% Keep legacy CSVs, cache files and intermediate figures out of the export.
stage=string(tempname); mkdir(stage);
removeStage=onCleanup(@()rmdir(stage,"s"));
cfg=struct("resultsDirectory",r,"outputDirectory",stage, ...
    "demFile",syn,"syntheticDemFile",syn, ...
    "comparisonObjective","information","comparisonNetworkSize",10, ...
    "measurementNoiseSeed",5000);
south.projectRoot=root; polar.projectRoot=root;
south.outputDirectory=stage; polar.outputDirectory=stage;
for k=1:8
    checkCase(south.studies{k},0,84794);
    checkCase(polar.studies{k},-75,3110);
end
report=struct("out",out,"southernStudies",south.studySummaryFiles, ...
    "polarStudies",polar.studySummaryFiles);
fprintf("\nSelected source summaries (information, then coverage)\n");
disp([report.southernStudies(:),report.polarStudies(:)]);
if ~opts.TablesOnly
    mc=conferenceMonteCarlo(r,opts.MonteCarloFile,south);
    report.monteCarloFile=mc.file;
end
[south.database,south.trackingIndices,report.databaseSource]= ...
    conferenceDatabase(south,polar,opts.DatabaseFile,syn,stage);
polar.database=south.database;
fprintf("Verified southern campaign: %s\n",report.databaseSource);
polar.scores=conferencePolarScores(polar,south.database,cfg);
report.polarScores=polar.scores;
if any(polar.scores.Changed)
    fprintf(2,["%d of %d polar networks differ from the archive on the southern model. "+ ...
        "Figure 16 and Table 7 use reevaluated scores at the original sites.\n"], ...
        nnz(polar.scores.Changed),height(polar.scores));
    disp(polar.scores);
end
raw=buildManuscriptTables(south,cfg);
comparison=conferenceComparison(south,polar,cfg);
report.networks=raw.networkSummary;
report.comparison=comparison;
report.gains=conferenceGains(report.networks);
if ~isfolder(out), mkdir(out); end
writetable(report.polarScores,fullfile(out,"polar_score_comparison.csv"));
report.tables=writeConferenceTables(raw,comparison,out);
disp(report.gains);
if opts.TablesOnly, return; end
review=fullfile(out,"review_png");
if ~isfolder(review), mkdir(review); end
[dem,~]=digitalElevationModel.loadTriaxialLunarDem(syn,1737.4,24,48);
% One call per paper figure or related family. Journal loaders are never used.
conferenceGeometry(south,fullDem,syn,stage,out);                 % 1-8
conferencePerformancePlots(south,polar,mc,report.gains,dem,out); % 9-11,14-16
report.tracking=conferenceTracking(south,dem,cfg,out);           % 12,17
screen=plotMeasurementScreeningBreakdown(south,polar,cfg);
close(screen.figure);
conferenceScreening(screen,out);                                 % 13
report.screening=screen.summaryTable;
report.figures="AAS"+["01","02a","02b","03a","03b",reshape(compose("%02d",(4:17).'),1,[])];
for name=report.figures
    for f=[fullfile(out,name+".eps"),fullfile(review,name+".png")]
        info=dir(f);
        assert(~isempty(info) && info.bytes>0,"AAS:MissingExport","Missing %s",f);
    end
end
fprintf("\nVerified %d EPS/PNG pairs and %d LaTeX tables in %s\n", ...
    numel(report.figures),numel(report.tables),out);
end

function checkCase(s,north,count)
assert(numel(s.runStates)==20 && numel(s.bestObjectives)==20 && ...
    all(isfinite(s.bestObjectives)) && abs(min(s.bestObjectives)-s.overallBestObjective)<1e-7, ...
    "AAS:Runs","Missing, inconsistent or nonfinite GA results.");
for k=1:20
    b=s.runStates{k}; lat=rad2deg(b.bestSensorLatitudesRad(:));
    assert(b.numberOfCandidates==count && numel(lat)==s.config.networkSize && ...
        all(lat>=-90-1e-8 & lat<=north+1e-8),"AAS:Domain", ...
        "Check the campaign date, sensor count, latitude bounds and database.");
end
end

function restoreState(oldPath,vis,oldRng)
path(oldPath); set(groot,"DefaultFigureVisible",vis); rng(oldRng);
end
