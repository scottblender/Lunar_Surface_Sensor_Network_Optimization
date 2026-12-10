function tests=testContinuousGpuHardware
% Explicit GPU hardware test; compare against original continuous CPU implementation.
tests=functiontests(localfunctions);
end
function setupOnce(~)
root=fileparts(fileparts(fileparts(mfilename("fullpath")))); addpath(root); setupProject;
addpath(fullfile(root,"tests","fixtures"));
if ~canUseGPU, error("continuousGPU:Unavailable","GPU hardware required."); end
end
function testOffGridAndSeam(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
[db,~]=createRevisedStudyFixture(folder,[600;1200;1800]);
nt=numel(db.tracking.times);
db.ephemeris.earthPositionsMci=repmat([384400;0;0],1,nt);
db.ephemeris.sunPositionsMci=repmat([0;149597870.7;0],1,nt);
a=linspace(-pi/2,pi/2,25).'; b=linspace(0,2*pi,49).';
dem=griddedInterpolant({a,b},2*cos(a)*cos(b.'),'linear','nearest');
f=createContinuousGpuObjective(db,dem,2);
z=deg2rad([20 60 -35 150 54 -70; 89.5 179.9 -89.5 -179.9 0 0; 15 -0.001 -25 179 65 45]);
expected=zeros(size(z,1),1);
for j=1:size(z,1)
    expected(j)=optimization.continuousInformationObjective(z(j,:),db,dem);
end
verifyEqual(testCase,f(z),expected,'AbsTol',1e-8,'RelTol',1e-9);
verifyEqual(testCase,f(z(1,:).'),expected(1),'AbsTol',1e-8,'RelTol',1e-9);
verifyEqual(testCase,f(repmat(z(1,1:2),1,3)),db.objective.infeasiblePenalty);
end
