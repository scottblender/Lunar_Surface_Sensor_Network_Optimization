function [numbered,descriptive]=manuscriptFigureNames(stems)
% EPS basenames used by sn-article.tex, in figure order.
% Figure 6 is drawn in TikZ. Lettered files are panels of a single figure.
files=[
    "reference_frame_moon_centered", "Fig1a";
    "reference_frame_sensor_centered", "Fig1b";
    "design_rso_family_mcrf_3d", "Fig2";
    "angles_only_right_ascension_geometry", "Fig3a";
    "angles_only_declination_geometry", "Fig3b";
    "Exclusion_Constraint_Schematic", "Fig4";
    "geographic_design_domains", "Fig5";
    "cpu_gpu_comparison", "Fig7";
    "full_lola_domain_locations", "Fig8";
    "global_monte_carlo_comparison", "Fig9";
    "clps_discrete_convergence", "Fig10";
    "clps_polar_frequency", "Fig11";
    "global_network_boxplots", "Fig12";
    "global_diminishing_returns", "Fig13";
    "global_discrete_polar_locations", "Fig14";
    "global_discrete_convergence", "Fig15";
    "global_monte_carlo_by_size", "Fig16";
    "rso_geometry_performance", "Fig17";
    "design_rso_tracking_performance", "Fig18";
    "operational_spacecraft_orbits", "Fig19";
    "operational_spacecraft_tracking", "Fig20";
    "clps_dem_elevation_profiles", "Fig21";
    "dem_profile_comparison", "Fig22";
    "three_dem_geographic_comparison", "Fig23";
    "continuous_discrete_convergence", "Fig24";
    "continuous_discrete_locations", "Fig25";
    "global_polar_ga_south", "Fig26";
    "global_polar_ga_north", "Fig27";
    "global_polar_pso_south", "Fig28";
    "global_polar_pso_north", "Fig29";
    "global_polar_abc_south", "Fig30";
    "global_polar_abc_north", "Fig31";
    "LOLA_Global_DEM", "Fig32a";
    "Synthetic_Lunar_DEM", "Fig32b";
    "Synthetic_Lunar_DEM_Revised", "Fig32c";
    "fe_budget_comparison", "Fig33";
    "independent_run_comparison", "Fig34";
];
descriptive=files(:,1);
numbered=files(:,2);
if nargin==0, return, end
stems=string(stems);
[known,index]=ismember(stems,descriptive);
if any(~known,"all")
    error("manuscript:UnknownFigure","No manuscript figure number for %s.", ...
        strjoin(stems(~known),", "));
end
numbered=reshape(numbered(index),size(stems));
end
