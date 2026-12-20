function xy=conferenceWinningSites(south,polar)
% Derive compact coordinates without changing the historical candidate IDs.
% The two domains have independent numbering. Retain the original southern
% index order for operational EKF noise draws, then append other polar sites.
points=cell(1,2); campaigns={south,polar};
for domain=1:2
    studies=campaigns{domain}.studies;
    sites=cell(size(studies));
    for k=1:numel(studies)
        s=studies{k}; b=s.runStates{s.overallBestRunIndex};
        sites{k}=double([s.overallBestSensorIndices(:), ...
            b.bestSensorLatitudesRad(:),b.bestSensorLongitudesRad(:)]);
    end
    rows=unique(vertcat(sites{:}),"rows","sorted");
    assert(all(isfinite(rows),"all") && numel(unique(rows(:,1)))==size(rows,1), ...
        "AAS:SiteConflict","One candidate ID has inconsistent saved coordinates within a domain.");
    points{domain}=rows(:,2:3);
end
xy=unique(vertcat(points{:}),"rows","stable");
end
