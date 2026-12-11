function data=loadManuscriptGlobalMonteCarlo(ctx)
% Reuse the same size-matched uniform global random cohorts used in production.
% If a cohort is missing, reproduce it using the original sampler and seed.
sizes=unique(ctx.full.networkSize); data=cell(numel(sizes),1);
for j=1:numel(sizes)
    n=sizes(j); cases=ctx.full(ctx.full.networkSize==n,:);
    values=[]; ids=[];
    for k=1:height(cases)
        file=fullfile(ctx.options.FullStudy,cases.name(k),"global_monte_carlo.csv");
        if ~isfile(file), continue; end
        t=readtable(file); v=t.NegativeInformationGain; q=t{:,3:end};
        if height(t)~=ctx.study.config.monteCarloSamples || size(q,2)~=n || any(~isfinite(v))
            error("manuscript:MC","Invalid saved reference: %s",file);
        end
        if isempty(values), values=v; ids=q;
        elseif ~isequal(ids,q) || max(abs(values-v))>1e-8, error("manuscript:MC","Reference cohorts differ for N_s=%d.",n); end
    end
    if isempty(values)
        cacheDir=fullfile(ctx.options.SearchDirectory,"global_mc_cache");
        if ~isfolder(cacheDir), mkdir(cacheDir); end
        file=fullfile(cacheDir,sprintf("global_mc_regenerated_n%d.mat",n));
        a=load(ctx.study.config.masterDatabaseFile,"database"); [views,~]=derivePaperDomains(a.database);
        selection=readtable(fullfile(ctx.options.FullStudy,cases.name(1),"selected_network.csv"));
        info=dir(ctx.study.config.masterDatabaseFile);
        signature=struct("database",string(ctx.study.config.masterDatabaseFile),"seed",ctx.study.config.monteCarloSeed, ...
            "count",ctx.study.config.monteCarloSamples,"size",n,"dbDate",info.datenum);
        if isfile(file)
            a=load(file,"benchmark","signature"); 
            if ~isequaln(a.signature,signature), error("manuscript:MC","Stale regenerated MC cache."); end
            benchmark=a.benchmark;
        else
            benchmark=benchmarkGlobalNetworks(views.global,n,signature.count,signature.seed,selection.MasterCandidateId(:));
            save(file,"benchmark","signature","-v7.3");
        end
        values=benchmark.objectives; ids=benchmark.masterCandidateIds;
    end
    for k=1:height(cases)
        if abs(mean(values>=cases.objective(k))-cases.fractionRandomNoBetter(k))>1e-12
            error("manuscript:MC","Saved empirical percentile differs from reference: %s",cases.name(k));
        end
    end
    data{j}=struct("size",n,"objectives",values,"ids",ids);
end
end
