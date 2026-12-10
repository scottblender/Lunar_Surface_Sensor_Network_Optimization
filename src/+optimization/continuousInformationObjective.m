function [J,elevation,horizon,azimuth] = continuousInformationObjective(z,database,dem)
% Evaluate an unsnapped [latitude longitude] network in radians using a cached DEM.
% Recompute the horizon, visibility and measurement Jacobians for EVERY evaluation.
xy=reshape(double(z),2,[]).';
lat=xy(:,1); lon=mod(xy(:,2),2*pi);
if any(~isfinite(xy),"all") || any(abs(lat)>pi/2)
    J=database.objective.infeasiblePenalty; elevation=[]; horizon=[]; azimuth=[]; return
end
xyz=[cos(lat).*cos(lon),cos(lat).*sin(lon),sin(lat)];
if size(unique(round(xyz,12),"rows"),1)~=numel(lat)
    J=database.objective.infeasiblePenalty; elevation=[]; horizon=[]; azimuth=[]; return
end
c=database.config; R=c.moon.radiusKm;
elevation=dem(lat,lon);
if any(~isfinite(elevation)), error("continuous:DEM","Nonfinite DEM elevation."); end
[azimuth,horizon]=digitalElevationModel.buildMaximumTerrainHorizonDatabase( ...
    lat,lon,dem,c.terrain.maximumRangeKm,c.terrain.rangeStepKm,c.terrain.horizonAzimuthStepRad,R);
t=double(database.tracking.times(:));
[earth,sun]=optimization.selectEphemerides(database,t);
availability=optimization.buildFilteredVisibilityDatabase(t,double(database.truth.optimizationStateHistories), ...
    lat,lon,dem,azimuth,horizon,earth,sun,c.visibility.minimumElevationRad,c.terrain.horizonMarginRad, ...
    c.visibility.earthRadiusKm,c.visibility.sunRadiusKm,c.visibility.sunMinimumAngularSeparationRad, ...
    R,c.moon.theta0Rad,2*pi/c.moon.siderealPeriodSeconds,c.visibility.earthMinimumAngularSeparationRad);
local=database;
local.candidates=struct("latitudesRad",lat,"longitudesRad",lon,"sensorElevationsKm",elevation);
H=optimization.computeSelectedJacobians(local,(1:numel(lat)).');
if size(database.measurement.covariance,3)~=1
    error("continuous:Covariance","Continuous coordinates require shared measurement covariance.");
end
J=optimization.informationObjective(true(numel(lat),1),database.prior.initialCovariances, ...
    database.tracking.stateTransitionHistories,database.tracking.processNoiseHistories,H,logical(availability), ...
    database.measurement.covariance,database.estimation.stateScales,database.estimation.objectWeights);
end
