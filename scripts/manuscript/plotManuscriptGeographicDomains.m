function plotManuscriptGeographicDomains(ctx)
% Existing independent geographic-domain figure generator.
plotGeographicDesignDomains(string(ctx.study.config.masterDatabaseFile),ctx.options.FullDem,ctx.out,true);
end
