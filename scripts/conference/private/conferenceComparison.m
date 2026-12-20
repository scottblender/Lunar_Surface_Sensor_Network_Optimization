function T=conferenceComparison(south,polar,cfg)
% Evaluate both information winners in physical coordinates on the same model.
db=south.database; campaigns={south,polar}; values=zeros(6,2);
for i=1:2
    s=campaigns{i}.studies{4,1}; b=s.runStates{s.overallBestRunIndex};
    lat=b.bestSensorLatitudesRad(:); lon=b.bestSensorLongitudesRad(:);
    av=optimization.buildFilteredVisibilityAtLocations(db,lat,lon,cfg);
    val=optimization.validateNetworkEkfAtLocations(db,lat,lon,av,cfg);
    seen=reshape(any(av,1),numel(db.tracking.times),[]);
    gap=0;
    for j=1:size(seen,2)
        gap=max(gap,max(diff(find([true;seen(:,j);true]))-1));
    end
    coverage=b.bestCoverageScore; information=b.bestInformationScore;
    if i==2
        row=polar.scores.Objective=="information" & polar.scores.Sensors==10;
        assert(nnz(row)==1,"AAS:PolarTable","Missing polar information winner.");
        coverage=polar.scores.CommonCoverage(row);
        information=polar.scores.CommonInformation(row);
    end
    assert(abs(mean(sum(seen,1))-coverage)<1e-6, ...
        "AAS:Coverage","Visibility and coverage disagree on the common model.");
    values(:,i)=[b.numberOfCandidates;numel(lat);coverage; ...
        information;mean(val.rmsPositionErrorKm);gap*median(diff(db.tracking.times))/60];
end
T=table(["Candidate sites";"Sensors";"Coverage";"Information"; ...
    "Mean position RMSE (km)";"Longest gap (min)"],values(:,1),values(:,2), ...
    'VariableNames',{'Quantity','SouthernHemisphere','RestrictedSouthPolar'});
end
