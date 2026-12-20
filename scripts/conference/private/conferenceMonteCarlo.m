function mc=conferenceMonteCarlo(r,file,south)
% Date/version matching follows archive/scripts/manuscript/plotMonteCarloConferenceFigure.
config=south.configuration;
config.resultsDirectory=r; config.monteCarloResultsFile=file;
config.requiredSamplingMode="global_uniform_database";
config.optimizationCampaignDates=config.campaignDates;
mc.file=resolveMonteCarloResults(config);
assert(mc.file~="","AAS:MC","No completed v7 uniform-network MC for the September AAS runs under %s. Supply MonteCarloFile.",r);
a=load(mc.file,"studyState"); s=a.studyState;
for j=1:2
    mode=config.objectiveModes(j);
    ii=find(lower(string(s.config.nominalObjectiveModes))==mode,1);
    for k=1:4
        kk=find(s.config.networkSizes==config.networkSizes(k),1);
        c=s.cases{ii,kk}; field=mode+"Score";
        x=-double(c.rso.(field)); b=-double(c.nominal.rso.(field));
        assert(c.completedRuns==1000 && numel(x)==1000 && all(isfinite(x(:))) && ...
            abs(b-south.studies{k,j}.overallBestObjective)<1e-6, ...
            "AAS:MC","MC sample count or GA reference mismatch for %s N=%d.",mode,config.networkSizes(k));
        mc.values(:,k,j)=x(:); mc.nominal(k,j)=b;
    end
end
end

function resultsFile = resolveMonteCarloResults(config)
resultsFile = "";
if strlength(config.monteCarloResultsFile) > 0
    if isfile(config.monteCarloResultsFile)
        data = load(config.monteCarloResultsFile,"studyState");
        if isfield(data,"studyState") && isFullStudy(data.studyState,config)
            resultsFile = config.monteCarloResultsFile;
        end
    end
    return
end

files = dir(fullfile(config.resultsDirectory,"monte_carlo_robustness", ...
    "**","monte_carlo_results.mat"));
if isempty(files), return, end
[~,order] = sort([files.datenum],"descend");
files = files(order);
for fileIndex = 1:numel(files)
    candidate = string(fullfile(files(fileIndex).folder,files(fileIndex).name));
    try
        data = load(candidate,"studyState");
        if isfield(data,"studyState") && isFullStudy(data.studyState,config)
            resultsFile = candidate;
            return
        end
    catch
    end
end
end

function tf = isFullStudy(studyState,config)
tf = isstruct(studyState) && isfield(studyState,"completed") && ...
    studyState.completed && isfield(studyState,"version") && ...
    string(studyState.version) == "lunar_surface_monte_carlo_global_v7" && ...
    isfield(studyState,"config") && ...
    isfield(studyState.config,"networkSizes") && ...
    isfield(studyState.config,"nominalObjectiveModes") && ...
    isfield(studyState.config,"samplingMode") && ...
    string(studyState.config.samplingMode) == config.requiredSamplingMode;
if ~tf, return, end
networkSizes = double(studyState.config.networkSizes(:).');
objectiveModes = lower(string(studyState.config.nominalObjectiveModes(:).'));
tf = all(ismember(config.networkSizes,networkSizes)) && ...
    all(ismember(config.objectiveModes,objectiveModes));

if tf && ~isempty(config.optimizationCampaignDates)
    if ~isfield(studyState.config,"optimizationCampaignDates")
        tf = false;
        return
    end
    sourceDates = string(studyState.config.optimizationCampaignDates(:));
    tf = isequal(sort(sourceDates),sort(config.optimizationCampaignDates));
end
end
