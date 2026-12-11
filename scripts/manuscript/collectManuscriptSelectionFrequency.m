function [freq,selected]=collectManuscriptSelectionFrequency(ctx,caseName,hemi)
% Percentage of independent networks selecting >=1 location in each bin.
folder=fullfile(ctx.options.FullStudy,caseName);
a=load(fullfile(folder,"domain_manifest.mat"),"database"); candidates=a.database.candidates;
runs=readtable(fullfile(folder,"independent_runs.csv"));
if height(runs)~=ctx.study.config.numberOfRuns, error("journal:Frequency","Incomplete run cohort."); end
edges=-90:10:0; if hemi=="north", edges=0:10:90; end
counts=zeros(9,12);
for j=1:height(runs)
    a=load(fullfile(folder,sprintf("seed_%d",runs.seed(j)),"checkpoint.mat"),"record");
    ids=a.record.ids(:); lat=rad2deg(candidates.latitudesRad(ids)); lon=mod(rad2deg(candidates.longitudesRad(ids)),360);
    keep=lat<0; if hemi=="north", keep=lat>=0; end
    counts=counts+(histcounts2(lat(keep),lon(keep),edges,0:30:360)>0);
end
freq=100*counts/height(runs);
t=readtable(fullfile(folder,"selected_network.csv"));
selected=[t.LatitudeDeg,t.LongitudeDeg]; keep=selected(:,1)<0; if hemi=="north", keep=selected(:,1)>=0; end
selected=selected(keep,:);
end
