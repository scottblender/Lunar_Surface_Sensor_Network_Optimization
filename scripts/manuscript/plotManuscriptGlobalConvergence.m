function plotManuscriptGlobalConvergence(ctx)
plotManuscriptDiscreteConvergence(ctx,"global",unique(ctx.full.networkSize(ctx.full.domain=="global")),"global_discrete_convergence.eps");
end
