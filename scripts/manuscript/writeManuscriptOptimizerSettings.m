function writeManuscriptOptimizerSettings(out)
% Editable static manuscript table; preserve definitions and source citations.
if ~isfolder(out), mkdir(out); end
lines=["\begin{table}[htbp]";
    "    \centering";
    "    \caption{Network optimization settings by solver.}";
    "    \label{tab:optimizer_parameters}";
    "    \small";
    "    \begin{tabular}{@{}p{0.14\linewidth}p{0.39\linewidth}p{0.39\linewidth}@{}}";
    "        \toprule";
    "        Solver & Candidate representation & Solver settings \\";
    "        \midrule";
    "        GA & Integer candidate indices with strict ordering & 60 networks per generation by default. No individuals are copied unchanged as elites. With population size $P$, the generation limit after initialization is $B/P-1$. \\";
    "        PSO & Continuous particles rounded to candidate indices before evaluation & MATLAB \texttt{particleswarm}. 60 particles by default. With swarm size $P$, the iteration limit after initialization is $B/P-1$. Infeasible rounded networks receive a penalty. \\";
    "        ABCO & Discrete food sources containing distinct candidate indices & 60 bees and 30 trial networks by default. A trial network is replaced after 20 unsuccessful attempts to improve it. The search stops at $B$ FEs. \\";
    "        \bottomrule";
    "    \end{tabular}";
    "\end{table}"];
writelines(lines,fullfile(out,"optimizer_parameters.tex"));
end
