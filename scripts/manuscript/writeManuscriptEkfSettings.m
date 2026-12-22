function writeManuscriptEkfSettings(out)
% Editable static manuscript table; preserve definitions and source citations.
if ~isfolder(out), mkdir(out); end
lines=["\begin{table}[htbp]";
    "    \centering";
    "    \caption{IOD calibration and EKF settings.}";
    "    \label{tab:ekf_parameters}";
    "    \small";
    "    \begin{tabular}{@{}p{0.41\linewidth}p{0.53\linewidth}@{}}";
    "        \toprule";
    "        Parameter & Value or procedure \\";
    "        \midrule";
    "        IOD reference orbit & 50-km circular polar orbit with right ascension of the ascending node $37^\circ$ and initial argument of latitude $0^\circ$ \\";
    "        IOD reference sensor & $89.505332^\circ$S, $102.857143^\circ$E \\";
    "        IOD sampling & 10-s grid, 15 measurements, first 40\% of the three-day arc searched \\";
    "        IOD realizations and prior & 500 noise realizations. Sample covariance of converged refined states used as common $\mathbf P_0$. \\";
    "        RA and Dec noise & Independent zero-mean Gaussian errors with standard deviation 1 arcsec in each angle \\";
    "        Acceleration process-noise intensity & $q_a=10^{-15}~\mathrm{km}^2/\mathrm{s}^3$ \\";
    "        EKF evaluation grid & 600 s over 72 h, with 432 post-initial epochs \\";
    "        Initial state perturbation & $\mathbf L_0\mathbf d/\|\mathbf d\|_2$, where $\mathbf d=[1,-1,0.5,0.25,-0.25,0.125]^T$ and $\mathbf L_0\mathbf L_0^T=\mathbf P_0$ is the lower Cholesky factorization \\";
    "        Information normalization & $1~\mathrm{km}$ and $10^{-3}~\mathrm{km/s}$ per position and velocity component, respectively \\";
    "        RSO weights & Equal weights over the 20 design RSOs \\";
    "        \bottomrule";
    "    \end{tabular}";
    "\end{table}"];
writelines(lines,fullfile(out,"ekf_parameters.tex"));
end
