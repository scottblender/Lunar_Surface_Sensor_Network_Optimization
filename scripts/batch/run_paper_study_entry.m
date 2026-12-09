% One MATLAB process owns the campaign. Bootstrap from the script location.
projectRoot=fileparts(fileparts(fileparts(mfilename("fullpath"))));
cd(projectRoot); addpath(projectRoot); setupProject;
requestFile=string(getenv("LUNAR_PAPER_STUDY_REQUEST"));
assert(strlength(requestFile)>0 && isfile(requestFile),"paperStudy:RequestFile", ...
    "Set LUNAR_PAPER_STUDY_REQUEST to an existing JSON request file.");
request=jsondecode(fileread(requestFile));
expectedDemFile="";
if isfield(request,"expectedDemFile"), expectedDemFile=string(request.expectedDemFile); end
config=paperStudyConfiguration(string(request.databaseFile),string(request.outputDirectory),expectedDemFile);
config.validateOnly=request.validateOnly;
if isfield(request,"originalAnchorsFile")
    % A revised DEM comparison uses the original three CLPS centers only.
    anchors=readtable(string(request.originalAnchorsFile),"TextType","string");
    if isfield(request,"finalizeOnly"), config.finalizeOnly=request.finalizeOnly; end
    if isfield(request,"revisedDemFile")
        if isfield(config,"finalizeOnly") && config.finalizeOnly
            assert(isfile(string(request.revisedDatabaseFile)),"paperStudy:MissingRevision", ...
                "Finalization requires a completed revised database.");
        end
        fullTerrain=isfield(request,"fullTerrain") && request.fullTerrain;
        config.masterDatabaseFile=buildRevisedClpsDatabase(string(request.databaseFile), ...
            string(request.revisedDemFile),anchors,string(request.revisedDatabaseFile),request.validateOnly, ...
            request.useParallel,request.maxWorkers,fullTerrain);
        if request.validateOnly
            fprintf("Revised CLPS DEM preflight complete.\n");
            fprintf("Planned cases: clps_revised_n3_ga, clps_revised_n3_pso, clps_revised_n3_abc.\n");
            return
        end
    end
    config.clpsRevisedOnly=true;
    config.neighborhoodSiteIds=anchors.SiteId;
    config.globalNetworkSizes=[];
    config.optimizers=["GA","PSO","ABC"];
end
study=runRevisedPaperStudy(config);
fprintf("\nFinal study status: %s\n",study.status);
if ~config.validateOnly
    assert(study.status=="complete","paperStudy:Incomplete","Study did not finish.");
end
