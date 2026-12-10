function objective=createContinuousGpuObjective(database,dem,batchSize)
% Fully batched continuous terrain/visibility and shared covariance kernel.
% Keep DEM, trajectory arrays and invariant ephemerides on GPU throughout search.
arguments
    database (1,1) struct
    dem (1,1) griddedInterpolant
    batchSize (1,1) double {mustBeInteger,mustBePositive} = 60
end
if string(dem.Method)~="linear", error("continuousGPU:Interpolation","Expected linear DEM interpolation."); end
latGrid=gpuArray(double(dem.GridVectors{1}(:)));
lonGrid=gpuArray(double(dem.GridVectors{2}(:)));
grid=gpuArray(double(dem.Values));
nl=numel(latGrid); nm=numel(lonGrid);
c=database.config; R=c.moon.radiusKm; t=double(database.tracking.times(:));
truth=gpuArray(double(database.truth.optimizationStateHistories(1:3,:,:)));
[earth,sun]=optimization.selectEphemerides(database,t);
earth=gpuArray(double(earth)); sun=gpuArray(double(sun));
angle=c.moon.theta0Rad+2*pi/c.moon.siderealPeriodSeconds*t;
ct=gpuArray(cos(angle)); st=gpuArray(sin(angle));
ranges=(c.terrain.rangeStepKm:c.terrain.rangeStepKm:c.terrain.maximumRangeKm).';
if isempty(ranges) || ranges(end)<c.terrain.maximumRangeKm
    ranges(end+1,1)=c.terrain.maximumRangeKm;
end
sd=gpuArray(sin(ranges/R)); cd=gpuArray(cos(ranges/R));
na=max(1,ceil(2*pi/c.terrain.horizonAzimuthStepRad));
step=2*pi/na;
az=(0:na-1)*step; sa=gpuArray(sin(az)); ca=gpuArray(cos(az));
nt=numel(t); no=size(truth,3);
minElevation=c.visibility.minimumElevationRad;
margin=c.terrain.horizonMarginRad;
earthR=c.visibility.earthRadiusKm; sunR=c.visibility.sunRadiusKm;
earthKeep=c.visibility.earthMinimumAngularSeparationRad; sunKeep=c.visibility.sunMinimumAngularSeparationRad;
% All supported production DEMs use periodic [0,2*pi] longitude.
if double(dem.GridVectors{1}(1))>-pi/2+1e-10 || double(dem.GridVectors{1}(end))<pi/2-1e-10
    error("continuousGPU:Latitude","DEM must cover both poles.");
end
if double(dem.GridVectors{2}(1)) < -1e-10 || double(dem.GridVectors{2}(end)) < 2*pi-1e-10
    error("continuousGPU:Longitude","DEM must contain the canonical periodic longitude grid.");
end
[objective,~]=createBatchedInformationObjective(database,"gpu",batchSize,3,@geometry);

    function [xyz,gates]=geometry(z)
        lat=gpuArray(reshape(z(:,1:2:end).',[],1));
        lon=gpuArray(mod(reshape(z(:,2:2:end).',[],1),2*pi));
        n=numel(lat);
        elevation=arrayfun(@interpolate,lat,lon);
        radius=R+elevation;
        xyz=[radius.*cos(lat).*cos(lon),radius.*cos(lat).*sin(lon),radius.*sin(lat)];
        % Range x azimuth x site; exact spherical great-circle sampling.
        sl=reshape(sin(lat),1,1,n); cl=reshape(cos(lat),1,1,n);
        sinDest=max(-1,min(1,sl.*cd+cl.*sd.*ca));
        destLat=asin(sinDest);
        destLon=mod(reshape(lon,1,1,n)+atan2(sa.*sd.*cl,cd-sl.*sinDest),2*pi);
        terrainR=R+arrayfun(@interpolate,destLat,destLon);
        h=atan2(terrainR.*cd-reshape(radius,1,1,n),terrainR.*sd);
        horizon=reshape(permute(max(h,[],1),[3 2 1]),n,na);
        % Append the periodic azimuth endpoint exactly as the CPU routine.
        horizon=[horizon horizon(:,1)];
        site=gpuArray((1:n).'); epochs=gpuArray(1:nt); objects=gpuArray(reshape(1:no,1,1,no));
        gates=arrayfun(@visible,site,epochs,objects);

        function yes=visible(i,k,o)
            % Truth position in rotating coordinates for radial ENU terrain gate.
            x=truth(1,k,o); y=truth(2,k,o); zt=truth(3,k,o);
            co=ct(k); si=st(k);
            dx=x*co+y*si-xyz(i,1);
            dy=-x*si+y*co-xyz(i,2);
            dz=zt-xyz(i,3);
            a=lat(i); b=lon(i);
            east=-sin(b)*dx+cos(b)*dy;
            north=-sin(a)*cos(b)*dx-sin(a)*sin(b)*dy+cos(a)*dz;
            up=cos(a)*cos(b)*dx+cos(a)*sin(b)*dy+sin(a)*dz;
            azimuth=mod(atan2(east,north),2*pi);
            el=atan2(up,sqrt(east*east+north*north));
            index=min(na,floor(azimuth/step)+1);
            frac=(azimuth-(index-1)*step)/step;
            limit=(1-frac)*horizon(i,index)+frac*horizon(i,index+1);
            yes=el>=max(minElevation,limit+margin);
            if yes
                sx=xyz(i,1)*co-xyz(i,2)*si;
                sy=xyz(i,1)*si+xyz(i,2)*co;
                sz=xyz(i,3);
                lx=x-sx; ly=y-sy; lz=zt-sz;
                yes=bodyClear(lx,ly,lz,earth(1,k)-sx,earth(2,k)-sy,earth(3,k)-sz,earthR,earthKeep) && ...
                    bodyClear(lx,ly,lz,sun(1,k)-sx,sun(2,k)-sy,sun(3,k)-sz,sunR,sunKeep);
            end
        end
    end

    function value=interpolate(a,b)
        % Binary bracketing accommodates nonuniform pole and seam padding.
        lo=1; hi=nl;
        while hi-lo>1
            m=floor((lo+hi)/2);
            if a<latGrid(m), hi=m; else, lo=m; end
        end
        i=lo;
        lo=1; hi=nm;
        while hi-lo>1
            m=floor((lo+hi)/2);
            if b<lonGrid(m), hi=m; else, lo=m; end
        end
        j=lo;
        u=(a-latGrid(i))/(latGrid(i+1)-latGrid(i));
        v=(b-lonGrid(j))/(lonGrid(j+1)-lonGrid(j));
        value=(1-v)*((1-u)*grid(i,j)+u*grid(i+1,j))+v*((1-u)*grid(i,j+1)+u*grid(i+1,j+1));
    end
end

function yes=bodyClear(lx,ly,lz,bx,by,bz,rad,keep)
% Same finite-target occultation and angular separation logic as CPU.
tr=sqrt(lx*lx+ly*ly+lz*lz); br=sqrt(bx*bx+by*by+bz*bz);
yes=false;
if br>rad && tr>eps
    sep=acos(min(1,max(-1,(lx*bx+ly*by+lz*bz)/(tr*br))));
    tangent=sqrt((br-rad)*(br+rad));
    if tr<br-rad
        occult=-Inf;
    elseif tr<tangent
        occult=acos(min(1,max(-1,(br*br+tr*tr-rad*rad)/(2*br*tr))));
    else
        occult=asin(min(rad/br,1));
    end
    yes=sep>occult && sep>=keep;
end
end
