function conferenceScreening(a,out)
[fig,L]=journalFigure(1,2,7.2,4.45); L.Padding="compact"; L.TileSpacing="compact";
sets={a.fullPercent,a.polarPercent}; c=journalColors();
palette=[.69 .71 .74;c(2,:);c(1,:);.85 .66 .13;.47 .27 .57;c(3,:)];
labels=["Below horizon","Terrain","Earth","Sun","Earth and Sun","Accepted"];
names=["(a) Southern hemisphere","(b) Restricted south-polar"];
for j=1:2
    ax=nexttile(L); x=sets{j};
    assert(isequal(size(x),[20 6]) && all(abs(sum(x,2)-100)<1e-7),"Invalid screening totals.");
    b=barh(ax,1:20,x,.77,"stacked",EdgeColor="none");
    for k=1:6, b(k).FaceColor=palette(k,:); end
    ax.YDir="reverse"; xlim(ax,[0 100]); ylim(ax,[.4 20.6]); yticks(ax,1:20);
    xticks(ax,0:25:100); title(ax,names(j)); journalAxes(ax); ax.YAxis.FontSize=9;
    if j==1
        ylabel(ax,"Design RSO");
        lg=legend(ax,b,labels,NumColumns=3,Box="off",FontSize=10,Orientation="horizontal");
        lg.Layout.Tile="north";
    end
end
xlabel(L,"Sensor-epoch opportunities (%)",FontName="Arial",FontSize=11);
aasExport(fig,out,"13");
end
