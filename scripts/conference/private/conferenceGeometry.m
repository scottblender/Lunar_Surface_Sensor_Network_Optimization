function conferenceGeometry(south,fullDem,syn,stage,out)
% Isolate the journal filename mapper in a fresh directory. The data are AAS data.
[terrain,~]=digitalElevationModel.loadTriaxialLunarDem(fullDem,1737.4,24,48);
[fig,L]=journalFigure(1,1,6.5,3.05);
ax=nexttile(L); [lon,lat]=meshgrid(0:.5:360,-90:.5:0);
imagesc(ax,[0 360],[-90 0],terrain(deg2rad(lat),deg2rad(lon)),[-10 12]);
axis(ax,"xy"); colormap(ax,gray(256)); hold(ax,"on"); c=journalColors();
% Southern named-region bounds from the same CLPS catalog used in Table 1.
patch(ax,[0 360 360 0],[-90 -90 -75 -75],c(1,:),FaceAlpha=.32,EdgeColor="none");
plot(ax,[0 360],[-75 -75],"-w",LineWidth=1.1);
plot(ax,[0 360],[-75 -75],"--",Color=c(1,:),LineWidth=1.3);
rectangle(ax,Position=[11.67 -86.22 41.36 2.92],EdgeColor=c(2,:),LineWidth=1.7);
rectangle(ax,Position=[112.33 -79.95 41.11 10.43],EdgeColor=c(2,:),LineWidth=1.7);
for j=1:2
    xx=[32.35 132.88]; yy=[-83.30 -69.52]; names=["Mons Mouton","Schrödinger Basin"];
    plot(ax,[xx(j) xx(j)],[-48 yy(j)],"-w",LineWidth=1.25);
    text(ax,max(42,xx(j)),-44,names(j),HorizontalAlignment="center",BackgroundColor="w", ...
        FontName="Arial",FontSize=10,Margin=2);
end
text(ax,258,-31,"Southern hemisphere",BackgroundColor="w",HorizontalAlignment="center",FontSize=11);
text(ax,260,-82,"Restricted south-polar band",BackgroundColor="w",HorizontalAlignment="center",FontSize=10);
xlabel(ax,"East longitude (deg)"); ylabel(ax,"Latitude (deg)");
xticks(ax,0:60:360); yticks(ax,-90:15:0); journalAxes(ax);
cb=colorbar(ax); cb.Label.String="Elevation (km)"; cb.FontSize=10;
aasExport(fig,out,"01",true);

% The orbit plot reads only the truth histories, epochs and lunar constants.
% Stage these fields even when the original database has been removed.
ctx.out=stage; ctx.study.config.masterDatabaseFile=fullfile(stage,"aas_orbits.mat");
database.truth=south.database.truth;
database.tracking.times=south.database.tracking.times;
database.config.moon=south.database.config.moon;
save(ctx.study.config.masterDatabaseFile,"database");
plotManuscriptMoonCenteredFrame(stage); plotManuscriptSensorCenteredFrame(stage);
plotManuscriptRightAscension(stage); plotManuscriptDeclination(stage);
plotManuscriptRsoPopulation(ctx);
plotManuscriptSingleDemMap(ctx,fullDem,"LOLA_Global_DEM");
plotManuscriptSingleDemMap(ctx,syn,"Synthetic_Lunar_DEM");
plotManuscriptExclusion(stage);
names=["reference_frame_moon_centered","reference_frame_sensor_centered", ...
    "angles_only_right_ascension_geometry","angles_only_declination_geometry", ...
    "design_rso_family_mcrf_3d","LOLA_Global_DEM","Synthetic_Lunar_DEM","Exclusion_Constraint_Schematic"];
source=manuscriptFigureNames(names);
dest="AAS"+["02a","02b","03a","03b","04","05","06","07"];
for i=1:numel(names)
    copyfile(fullfile(stage,source(i)+".eps"),fullfile(out,dest(i)+".eps"));
    copyfile(fullfile(stage,"review_png",source(i)+".png"), ...
        fullfile(out,"review_png",dest(i)+".png"));
end
workflow(out);
end

function workflow(out)
[fig,L]=journalFigure(1,1,6.7,2.02); ax=nexttile(L);
L.Padding="compact"; axis(ax,[0 100 0 32]); axis(ax,"off"); hold(ax,"on");
c=journalColors();
labels=["Terrain and\ncandidate sites","Propagate\n20 design RSOs","Visibility gates\nand Jacobians","Freeze the\ndatabase"; ...
    "Best feasible\nnetwork","Update GA\npopulation","Evaluate\n-I or -C","Choose distinct\nsensor sites"];
for r=1:2
    y=27-(r-1)*18;
    for k=1:4
        x=12.5+25*(k-1);
        rectangle(ax,Position=[x-10.6 y-4.5 21.2 9],EdgeColor=c(r,:), ...
            FaceColor=.93+.07*c(r,:),LineWidth=.8);
        text(ax,x,y,splitlines(replace(labels(r,k),"\n",newline)), ...
            FontName="Arial",FontSize=10,HorizontalAlignment="center",Interpreter="none");
        if k<4
            head=x+13.6; a=x+10.6; if r==2, head=x+11.4; a=x+14.4; end
            arrow(ax,a,y,head,y);
        end
    end
end
arrow(ax,87.5,22.5,87.5,13.5);
text(ax,25,17.9,"Return incumbent at FE limit",HorizontalAlignment="center",FontSize=9);
plot(ax,[37.5 37.5 87.5],[4.5 1 1],Color=c(2,:));
arrow(ax,87.5,1,87.5,4.5);
text(ax,62.5,1," Continue if evaluations remain ",FontSize=9, ...
    BackgroundColor="w",HorizontalAlignment="center",Margin=.5);
aasExport(fig,out,"08");
end

function arrow(ax,x,y,u,v)
plot(ax,[x u],[y v],Color=[.2 .2 .2],LineWidth=.8);
if x==u, marker="^"; if v<y, marker="v"; end
elseif x<u, marker=">"; else, marker="<"; end
plot(ax,u,v,marker,MarkerSize=4,MarkerFaceColor="k",MarkerEdgeColor="k");
end
