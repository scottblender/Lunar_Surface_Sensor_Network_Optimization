function journalPolarPanel(ax,dem,frequency,selected,hemi,anchors)
% North/south polar maps with shared fixed elevation and frequency scales.
% Optional CLPS reference markers are drawn beneath the selected sites.
if nargin<6, anchors=zeros(0,2); end
north=hemi=="north"; edges=-90:10:0; latGrid=-90:.75:0; if north, edges=0:10:90; latGrid=0:.75:90; end
[lon,lat]=meshgrid(0:1.5:360,latGrid); r=(lat+90)/90; if north, r=(90-lat)/90; end
z=dem(deg2rad(lat),deg2rad(lon)); shade=.22+.70*min(1,max(0,(z+10)/22));
surface(ax,r.*sind(lon),r.*cosd(lon),zeros(size(r)),repmat(shade,1,1,3),FaceColor="texturemap",EdgeColor="none");
hold(ax,"on");
blue=interp1([0 .25 .5 .75 1],[.91 .95 .99;.67 .81 .91;.30 .60 .79;.10 .38 .65;.03 .19 .38],linspace(0,1,101));
for i=1:9
    rr=(edges(i:i+1)+90)/90; if north, rr=(90-edges(i:i+1))/90; end
    for j=1:12
        v=frequency(i,j); if v<=0, continue; end
        th=linspace((j-1)*30,j*30,20);
        x=[rr(1)*sind(th) rr(2)*sind(fliplr(th))]; y=[rr(1)*cosd(th) rr(2)*cosd(fliplr(th))];
        patch(ax,x,y,ones(size(x)),blue(1+round(v),:),EdgeColor=[.95 .95 .95],LineWidth=.18);
    end
end
th=0:2:360;
for rr=[1/3 2/3 1]
    plot3(ax,rr*sind(th),rr*cosd(th),2*ones(size(th)),":",Color=[.38 .38 .38],LineWidth=.4);
end
% An oversized white circle keeps the CLPS anchor visible at coincident sites.
if ~isempty(anchors)
    keep=anchors(:,1)<0;
    if north, keep=anchors(:,1)>=0; end
    anchor=anchors(keep,:);
    ar=(anchor(:,1)+90)/90;
    if north, ar=(90-anchor(:,1))/90; end
    scatter3(ax,ar.*sind(anchor(:,2)),ar.*cosd(anchor(:,2)),3*ones(size(ar)), ...
        115,"w","o","filled",MarkerEdgeColor=[.12 .12 .12],LineWidth=1.15,Clipping="off");
end
rad=(selected(:,1)+90)/90; if north, rad=(90-selected(:,1))/90; end
markerSize=max(22,32-0.08*numel(rad)); edgeColor="w"; edgeWidth=.5;
if ~isempty(anchors), markerSize=58; edgeColor=[.20 .04 .04]; edgeWidth=.75; end
scatter3(ax,rad.*sind(selected(:,2)),rad.*cosd(selected(:,2)),4*ones(size(rad)),markerSize,[.76 .12 .12],"filled",MarkerEdgeColor=edgeColor,LineWidth=edgeWidth,Clipping="off");
for lon0=[0 90 180 270]
    align="center"; if lon0==90, align="left"; elseif lon0==270, align="right"; end
    text(ax,1.09*sind(lon0),1.12*cosd(lon0),4,string(lon0)+char(176),FontName="Arial",FontSize=9.5, ...
        HorizontalAlignment=align,VerticalAlignment="middle",Interpreter="tex",Clipping="off");
end
view(ax,2); axis(ax,"equal"); axis(ax,"off"); xlim(ax,[-1.25 1.25]); ylim(ax,[-1.25 1.25]);
end