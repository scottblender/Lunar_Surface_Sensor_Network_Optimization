% One MATLAB process owns the campaign. Bootstrap from the script location.
projectRoot=fileparts(fileparts(fileparts(mfilename("fullpath"))));
cd(projectRoot); addpath(projectRoot); setupProject;
requestFile=string(getenv("LUNAR_PAPER_STUDY_REQUEST"));
assert(strlength(requestFile)>0 && isfile(requestFile),"paperStudy:RequestFile", ...
    "Set LUNAR_PAPER_STUDY_REQUEST to an existing JSON request file.");
request=jsondecode(fileread(requestFile));
config=paperStudyConfiguration(string(request.databaseFile),string(request.outputDirectory));
config.validateOnly=request.validateOnly;
if isfield(request,"originalAnchorsFile")
    % A revised DEM comparison uses the original three CLPS centers only.
    anchors=readtable(string(request.originalAnchorsFile),"TextType","string");
    if isfield(request,"revisedDemFile")
        config.masterDatabaseFile=buildRevisedClpsDatabase(string(request.databaseFile), ...
            string(request.revisedDemFile),anchors,string(request.revisedDatabaseFile),request.validateOnly, ...
            request.useParallel,request.maxWorkers);
        if request.validateOnly
            fprintf("Revised CLPS DEM preflight complete.\n");
            fprintf("Planned cases: clps_revised_n3_ga, clps_revised_n3_pso, clps_revised_n3_abc, clps_revised_n3_surrogate.\n");
            return
        end
    end
    config.clpsRevisedOnly=true;
    config.neighborhoodSiteIds=anchors.SiteId;
    config.globalNetworkSizes=[];
    config.optimizers=["GA","PSO","ABC","SURROGATE"];
end
study=runRevisedPaperStudy(config);
fprintf("\nFinal study status: %s\n",study.status);
