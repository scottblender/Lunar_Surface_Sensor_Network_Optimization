function tests=testClpsDemElevations
tests=functiontests(localfunctions);
end
function setupOnce(~)
root=fileparts(fileparts(fileparts(mfilename("fullpath")))); addpath(root); setupProject;
end
function testEqualGridWithChangedAndUnchangedRegions(testCase)
folder=string(tempname); mkdir(folder); testCase.addTeardown(@()rmdir(folder,'s'));
lat=deg2rad((-90:1:90).'); lon=deg2rad((0:1:360).');
DEM=griddedInterpolant({lat,lon},zeros(numel(lat),numel(lon)),"linear","none");
old=fullfile(folder,"old.mat"); save(old,"DEM");
% A uniform 125-m offset around the first anchor only, on the same grid.
values=zeros(numel(lat),numel(lon)); values(abs(lat)<=deg2rad(10),abs(lon-pi)<=deg2rad(10))=0.125;
DEM.Values=values; revised=fullfile(folder,"revised.mat"); save(revised,"DEM");
anchors=table(["A";"B";"C"],[0;30;-30],[180;0;359], ...
    'VariableNames',{'SiteId','LatitudeDeg','LongitudeDeg'});
file=fullfile(folder,"anchors.csv"); writetable(anchors,file);
[report,figures]=compareClpsDemElevations(old,revised,file,SpacingKm=25,Visible="off");
testCase.addTeardown(@()close(figures));
verifyEqual(testCase,report.MeanDifferenceM,[125;0;0],'AbsTol',1e-10);
verifyEqual(testCase,report.RmsDifferenceM,[125;0;0],'AbsTol',1e-10);
verifyEqual(testCase,report.StdDifferenceM,zeros(3,1),'AbsTol',1e-10);
verifyEqual(testCase,report.ChangedPercent,[100;0;0]);
verifyEqual(testCase,report.AnchorDifferenceM,[125;0;0],'AbsTol',1e-10);
verifyEqual(testCase,numel(figures),3);
for k=1:numel(figures)
    verifyEqual(testCase,numel(findall(figures(k),'Type','axes')),3);
end
end
