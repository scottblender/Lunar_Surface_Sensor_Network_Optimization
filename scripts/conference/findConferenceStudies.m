function [south,polar]=findConferenceStudies(results,restricted)
% Locate the original September GA summaries even if their parent was moved.
% Each study_summary.mat contains all runStates. The 320 redundant run files
% and the database path recorded on the original PC are not required.
arguments
    results (1,1) string
    restricted (1,1) string = ""
end
if restricted=="", restricted=results; end
files=listStudies(results);
south=selectCases(files,results,["20260918","20260919"],12000,84794);
if restricted~=results, files=listStudies(restricted); end
polar=selectCases(files,restricted,"20260915",6000,3110);
end

function files=listStudies(folder)
assert(isfolder(folder),"AAS:Results","Results directory does not exist: %s",folder);
files=dir(fullfile(folder,"**","study_summary.mat"));
[~,order]=sort([files.datenum],"descend");
files=files(order);
end

function campaign=selectCases(files,folder,dates,budget,count)
sizes=[3 5 7 10]; modes=["information","coverage"];
cases=cell(4,2); sources=strings(4,2);
for i=1:numel(files)
    [~,name]=fileparts(files(i).folder);
    token=regexp(name,'_(\d{8})_\d{6}$','tokens','once');
    if isempty(token) || ~ismember(string(token{1}),dates), continue; end
    % The production polar sweep starts with I3 at 11:52:08 and ends
    % with C10 at 15:48:19. Earlier runs on the same date were trials.
    % Use study timestamps, not archive directory dates or file mtimes.
    if string(token{1})=="20260915"
        clockTime=str2double(name(end-5:end));
        if clockTime<115208 || clockTime>154819, continue; end
    end
    file=string(fullfile(files(i).folder,files(i).name));
    a=load(file,"studyState");
    if ~isfield(a,"studyState"), continue; end
    s=a.studyState;
    if ~isfield(s,"config") || ~isfield(s,"runStates") || ~iscell(s.runStates) || ...
            numel(s.runStates)~=20 || ~isfield(s,"bestObjectives") || ...
            numel(s.bestObjectives)~=20 || ~isfield(s,"overallBestRunIndex") || ...
            ~isfield(s,"overallBestSensorIndices") || ~isfield(s,"overallBestObjective")
        continue
    end
    c=s.config;
    if ~all(isfield(c,{'optimizer','networkSize','objectiveMode','functionEvaluationBudget','populationSize','baseSeed'})) || ...
            ~strcmpi(c.optimizer,"GA") || c.functionEvaluationBudget~=budget || ...
            c.populationSize~=60 || c.baseSeed~=1000, continue; end
    k=find(sizes==c.networkSize,1); j=find(modes==lower(string(c.objectiveMode)),1);
    if isempty(k) || isempty(j), continue; end
    ok=cellfun(@(b)isstruct(b) && isfield(b,"numberOfCandidates") && ...
        b.numberOfCandidates==count && isfield(b,"bestSensorLatitudesRad") && ...
        isfield(b,"bestSensorLongitudesRad"),s.runStates);
    if ~all(ok(:)), continue; end
    if sources(k,j)~=""
        % A copied archive is harmless, conflicting complete campaigns are not.
        if ~isequaln(cases{k,j}.bestObjectives(:),s.bestObjectives(:)) || ...
                ~isequaln(cases{k,j}.overallBestSensorIndices(:),s.overallBestSensorIndices(:))
            error("AAS:AmbiguousStudy", ...
                "Conflicting %s N=%d summaries: %s and %s. Set ResultsDirectory or RestrictedResultsDirectory to the intended archive.", ...
                modes(j),sizes(k),sources(k,j),file);
        end
        continue
    end
    cases{k,j}=s; sources(k,j)=file;
end
missing=sources=="";
if any(missing,"all")
    [k,j]=find(missing);
    labels=modes(j(:))+" N="+string(sizes(k(:)));
    error("AAS:MissingSummaries", ...
        "Found %d of 8 complete %d-candidate GA cases (%s) under %s. Missing: %s. "+ ...
        "Recover the original optimization_runs study_summary.mat files or point ResultsDirectory / RestrictedResultsDirectory at their archive. A journal database cannot replace GA results.", ...
        nnz(~missing),count,strjoin(dates,", "),folder,strjoin(labels(:),", "));
end
campaign.configuration=struct("resultsDirectory",folder,"networkSizes",sizes, ...
    "objectiveModes",modes,"numberOfRuns",20,"baseSeed",1000, ...
    "populationSize",60,"functionEvaluationBudget",budget,"campaignDates",dates);
campaign.studySummaryFiles=sources; campaign.studies=cases;
end
