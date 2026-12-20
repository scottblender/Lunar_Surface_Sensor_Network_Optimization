function blocks=writeConferenceTables(raw,comparison,out)
% Full floats, one per file. The console and file use the same literal TeX.
% Requires booktabs and tabularx. The AAS bibliography supplies Table 1 keys.
blocks=strings(7,1);
P=readtable(raw.plannedClpsFile,TextType="string",ReadVariableNames=true);
rows=[P.MissionTaskOrder P.Provider P.SiteRegion P.LatitudeRange P.LongitudeRange];
rows(ismissing(rows(:,2)),2)="--";
rows(:,3)=replace(rows(:,3),"Schrodinger","Schr"+char(92)+char(34)+"odinger");
for j=4:5
    rows(:,j)="$"+erase(erase(rows(:,j)," deg E")," deg")+"$";
end
blocks(1)=wrap("clpsLandingSites", ...
    "Planned CLPS missions and target-region bounds \cite{USGSMonsMouton2026,USGSReinerGamma2026,USGSMonsGruithuisenGamma2026,USGSSchrodinger2026}.", ...
    ">{\raggedright\arraybackslash}p{1.00in}>{\raggedright\arraybackslash}p{.92in}"+ ...
    ">{\raggedright\arraybackslash}Xcc", ...
    ["Mission / order & Provider & Site or region & Latitude ($^\circ$) & Longitude ($^\circ$ E) \\"; ...
    "\midrule";texRows(rows)],"tabularx");

a=readtable(raw.peaksFile,TextType="string",ReadVariableNames=true);
b=readtable(raw.cratersFile,TextType="string",ReadVariableNames=true);
blocks(2)=wrap("synthetic_dem_features", ...
    "Lunar peaks and large depressions in the synthetic DEM. Distances and elevations are in km, angles in degrees.", ...
    "lrrrrrr",["Peak & Diam. & Lat. & Lon. & Max. & Mean & Min. \\"; ...
    "\midrule";features(a);"\midrule"; ...
    "Depression & Diam. & Lat. & Lon. & Center & Rim mean & Depth \\"; ...
    "\midrule";features(b)],"tabular");

e=readtable(raw.exclusionFile,TextType="string",ReadVariableNames=true);
rows=[e.Body, "$\mathbf{r}_{\mathrm{"+e.Body+"}}$", ...
    compose("%.9g",e.RadiusKm),erase(e.MinimumSeparation," deg")];
blocks(3)=wrap("celestial_exclusion_parameters","Celestial-body exclusion parameters.", ...
    "lcrr",["Body & MCI position & Radius (km) & Minimum separation ($^\circ$) \\"; ...
    "\midrule";texRows(rows)],"tabular");

iod=readtable(raw.iodSummaryFile,TextType="string",ReadVariableNames=true);
v=iod.ValueMethod;
v=replace(v,["%","->","hp=","nu0=","P0","w_j","RAAN=","omega="], ...
    ["\%","$\rightarrow$","$h_p=$","$\nu_0=$","$\mathbf{P}_0$","$w_j$","$\Omega=$","$\omega=$"]);
blocks(4)=wrap("iod_prior_weighting","IOD calibration, fixed initial covariance, and optimization weights.", ...
    ">{\raggedright\arraybackslash}p{1.55in}X", ...
    ["Quantity & Value or method \\";"\midrule";texRows([iod.Quantity,v])],"tabularx");

% Value2 mixes integers, FE/run and seed ranges. Numeric inference drops
% both text rows. Treat all four CSV fields as text before reading any data.
opts=delimitedTextImportOptions("NumVariables",4);
opts.DataLines=[2 Inf]; opts.Delimiter=",";
opts.VariableTypes=["string","string","string","string"];
a=readtable(raw.gaParametersFile,opts);
rows=a{:,:};
rows=replace(rows,"N_s","$N_s$");
blocks(5)=wrap("optimization_parameters","Southern-hemisphere GA parameters. The restricted search uses 6,000 evaluations per run.", ...
    "llll",["Parameter & Value & Parameter & Value \\";"\midrule";texRows(rows)],"tabular");

T=raw.networkSummary;
conferenceGains(T); % validate both size grids before pairing
i=sortrows(T(string(T.Objective)=="Information objective",:),"Sensors");
c=sortrows(T(string(T.Objective)=="Coverage objective",:),"Sensors");
rows=[string(i.Sensors),compose("%.4f",i.BestValue),compose("%.4f",i.MeanFinalValue), ...
    compose("%.4f",i.StdDev),compose("%.2f",c.BestValue),compose("%.2f",c.MeanFinalValue),compose("%.2f",c.StdDev)];
rows(:,2:end)="$"+rows(:,2:end)+"$";
blocks(6)=wrap("network_summary","Final GA costs for 20 independent runs per objective and network size.", ...
    "crrrrrr",["& \multicolumn{3}{c}{Information, $J=-I$} & \multicolumn{3}{c}{Coverage, $J=-C$} \\"; ...
    "\cmidrule(lr){2-4}\cmidrule(lr){5-7}"; ...
    "$N_s$ & Best & Mean & Std. dev. & Best & Mean & Std. dev. \\"; ...
    "\midrule";texRows(rows)],"tabular");

val=comparison{:,2:3}; rows=strings(6,3); rows(:,1)=comparison.Quantity;
fmt=["%d","%d","%.2f","%.4f","%.6g","%.0f"];
for k=1:6
    for j=1:2, rows(k,j+1)=compose(fmt(k),val(k,j)); end
end
blocks(7)=wrap("domain_comparison","Information-driven ten-sensor networks evaluated using the same southern-hemisphere model.", ...
    "lrr",["Quantity & Southern hemisphere & Restricted south-polar \\"; ...
    "\midrule";texRows(rows)],"tabular");
if ~isfolder(out), mkdir(out); end
writelines(blocks,fullfile(out,"conference_table_latex.txt"),Encoding="UTF-8");
for k=1:numel(blocks)
    name=compose("Table%02d.tex",k);
    writelines(blocks(k),fullfile(out,name),Encoding="UTF-8");
    fprintf("\n%%%% %s\n%s\n",name,blocks(k));
end
end

function lines=features(T)
x=replace(string(T{:,1}),"Mons Andre","Mons Andr\'e");
for j=2:7
    fmt="%.2f"; if j>4, fmt="%.3f"; end
    x(:,j)=compose(fmt,T{:,j});
end
lines=texRows(x);
end

function r=texRows(x)
assert(~any(ismissing(x),"all"),"AAS:Table","Missing table entries.");
r=join(x," & ",2)+" \\";
end

function result=wrap(key,cap,cols,body,env)
width=""; if env=="tabularx", width="{\linewidth}"; end
lines=["\begin{table}[htbp]";"\centering\footnotesize"; ...
    "\setlength{\tabcolsep}{3pt}\renewcommand{\arraystretch}{.96}"; ...
    "\caption{"+cap+"}";"\label{tab:"+key+"}"; ...
    "\begin{"+env+"}"+width+"{@{}"+cols+"@{}}"; ...
    "\toprule";body(:);"\bottomrule";"\end{"+env+"}";"\end{table}"];
result=join(lines,newline);
end
