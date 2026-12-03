function config = paperStudyConfiguration(masterDatabaseFile,outputDirectory,expectedDemFile)
% PAPERSTUDYCONFIGURATION - Production defaults for the three-domain campaign.
arguments
    masterDatabaseFile (1,1) string
    outputDirectory (1,1) string
    expectedDemFile (1,1) string = ""
end
if expectedDemFile~=""
    if ~isfile(masterDatabaseFile) || ~isfile(expectedDemFile)
        error("paperStudy:MissingInput","The requested database and DEM must exist.");
    end
    saved=load(masterDatabaseFile,"database");
    expected=string(java.io.File(char(expectedDemFile)).getCanonicalPath());
    actual=string(java.io.File(char(saved.database.meta.demSource)).getCanonicalPath());
    if actual~=expected
        error("paperStudy:DemMismatch","Database DEM is %s, but the requested DEM is %s.",actual,expected);
    end
    fprintf("Verified database DEM: %s\n",actual);
    clear saved
end
config=struct("masterDatabaseFile",masterDatabaseFile,"outputDirectory",outputDirectory, ...
    "globalNetworkSizes",[3 5 7 10 25 100],"sideOrder",["nearside","farside","nearside"], ...
    "optimizers",["GA","PSO","ABC"],"functionEvaluationBudget",18000,"numberOfRuns",50, ...
    "objectiveBackend","gpu","resume",true,"validateOnly",false, ...
    "populationSize",60,"baseSeed",1000,"useParallel",false, ...
    "monteCarloSamples",1000,"monteCarloSeed",7000, ...
    "ekf",struct("measurementNoiseSeed",5000),"makePlots",true);
end
