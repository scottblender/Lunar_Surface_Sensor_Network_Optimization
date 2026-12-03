function tests=testGlobalDemElevations
tests=functiontests(localfunctions);
end
function setupOnce(~)
root=fileparts(fileparts(fileparts(mfilename("fullpath")))); addpath(root); setupProject;
end
function testRecoverKnownGlobalTrend(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
lat=deg2rad((-90:5:90).'); lon=deg2rad((0:5:360).');
[la,lo]=ndgrid(lat,lon);
base=.3*cos(la).*cos(lo);
DEM=griddedInterpolant({lat,lon},base,"linear","none");
synthetic=fullfile(folder,"Synthetic_Lunar_DEM.mat"); save(synthetic,"DEM");
% Same relief and grid; change the global reference field by known coefficients.
DEM.Values=base+.125+.25*sin(la);
full=fullfile(folder,"Full_Resolution_DEM.mat"); save(full,"DEM");
[r,fig]=compareGlobalDemElevations(synthetic,full,GridStepDeg=10,Visible="off");
testCase.addTeardown(@()close(fig));
verifyEqual(testCase,r.summary.MeanDifferenceM,125,'AbsTol',1e-9);
verifyEqual(testCase,r.trend.CoefficientM,[125;0;0;250;zeros(5,1)],'AbsTol',1e-8);
verifyLessThan(testCase,r.summary.DetrendedRmsM,1e-8);
verifyEqual(testCase,r.summary.LowDegreeExplainedPercent,100,'AbsTol',1e-8);
verifyEqual(testCase,r.metadata.LatitudeStepDeg,[5;5],'AbsTol',1e-10);
verifyEqual(testCase,numel(findall(fig,"Type","axes")),4);
end
function testLocalReliefIsNotRemovedByGlobalTrend(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
lat=deg2rad((-90:5:90).'); lon=deg2rad((0:5:360).');
[la,lo]=ndgrid(lat,lon);
DEM=griddedInterpolant({lat,lon},zeros(size(la)),"linear","none");
synthetic=fullfile(folder,"synthetic.mat"); save(synthetic,"DEM");
DEM.Values(abs(la)<deg2rad(15) & abs(lo-pi)<deg2rad(15))=.5;
full=fullfile(folder,"full.mat"); save(full,"DEM");
[r,fig]=compareGlobalDemElevations(synthetic,full,GridStepDeg=10,Visible="off");
testCase.addTeardown(@()close(fig));
verifyEqual(testCase,r.summary.MaxAbsDifferenceM,500,'AbsTol',1e-9);
verifyGreaterThan(testCase,r.summary.DetrendedRmsM,0);
verifyLessThan(testCase,r.summary.LowDegreeExplainedPercent,90);
verifyGreaterThan(testCase,r.summary.AreaAboveThresholdPercent,0);
verifyLessThan(testCase,r.summary.AreaAboveThresholdPercent,100);
end
