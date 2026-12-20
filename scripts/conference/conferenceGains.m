function g=conferenceGains(T)
% Best feasible scores, evaluated independently at each size, not nested additions.
names=["Information objective","Coverage objective"];
for j=1:2
    a=sortrows(T(string(T.Objective)==names(j),:),"Sensors");
    assert(isequal(a.Sensors(:),[3;5;7;10]) && all(isfinite(a.BestValue)), ...
        "AAS:Sizes","Each objective requires exactly one row per network size.");
    v(:,j)=-a.BestValue(:); %#ok<AGROW>
end
n=a.Sensors(:); d=diff(v)./diff(n);
g=table(n(1:end-1),n(2:end),d(:,1),d(:,2), ...
    'VariableNames',{'From','To','InformationPerSensor','CoveragePerSensor'});
end
