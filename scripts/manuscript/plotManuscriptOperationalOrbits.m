function info=plotManuscriptOperationalOrbits(ctx)
% One orbital period per representative spacecraft in the Moon-centered rotating frame.
% The initial states and lunar constants match the operational tracking validation.
reference=load(ctx.study.config.masterDatabaseFile,"database");
database=reference.database;
moon=database.config.moon;
epoch=database.prior.referenceTime;
clear database reference
[initialStates,catalog]=rsoGeneration.operationalRsos(moon.radiusKm,moon.muKm3S2);
if height(catalog)~=4
    error("manuscript:OperationalOrbits","Expected four representative spacecraft.");
end
omega=2*pi/moon.siderealPeriodSeconds;
scaleKm=1000;
[fig,layout]=journalFigure(2,2,6.7,5.6);
cleanup=onCleanup(@()close(fig));
layout.TileSpacing="compact";
layout.Padding="compact";
style=publicationPlotStyle();
[sx,sy,sz]=sphere(30);
lunarRadius=moon.radiusKm/scaleKm;
for k=1:height(catalog)
    elapsed=linspace(0,catalog.PeriodSeconds(k),501).';
    [~,states]=orbitDynamics.propagateLunarOrbit(initialStates(:,k),elapsed,moonMu=moon.muKm3S2);
    xyz=zeros(3,numel(elapsed));
    for j=1:numel(elapsed)
        rotating=referenceFrames.moonRotating(states(j,:).',epoch+elapsed(j), ...
            moon.theta0Rad,omega,"fromInertial");
        xyz(:,j)=rotating(1:3)/scaleKm;
    end

    ax=nexttile(layout,k);
    hold(ax,"on");
    ax.SortMethod="childorder";
    globe=surf(ax,lunarRadius*sx,lunarRadius*sy,lunarRadius*sz, ...
        FaceColor=style.moonColor,EdgeColor="none");
    azimuth=deg2rad(35);
    elevation=deg2rad(25);
    towardCamera=[sin(azimuth)*cos(elevation),-cos(azimuth)*cos(elevation),sin(elevation)];
    front=towardCamera*xyz>=0;
    rearPositions=xyz;
    rearPositions(:,front)=NaN;
    frontPositions=xyz;
    frontPositions(:,~front)=NaN;
    rear=plot3(ax,rearPositions(1,:),rearPositions(2,:),rearPositions(3,:), ...
        "--",Color=[0.27 0.46 0.59],LineWidth=1.2);
    trace=plot3(ax,frontPositions(1,:),frontPositions(2,:),frontPositions(3,:), ...
        Color=style.blueColor,LineWidth=1.8);
    start=scatter3(ax,xyz(1,1),xyz(2,1),xyz(3,1),28,style.redColor,"filled", ...
        MarkerEdgeColor="w",LineWidth=0.45);
    peak=max(lunarRadius,max(abs(xyz),[],"all"));
    outerTick=ceil(peak*2)/2;
    localLimit=1.08*outerTick;
    xlim(ax,[-localLimit localLimit]);
    ylim(ax,[-localLimit localLimit]);
    zlim(ax,[-localLimit localLimit]);
    daspect(ax,[1 1 1]);
    pbaspect(ax,[1 1 1]);
    xticks(ax,[-outerTick,0,outerTick]);
    yticks(ax,[-outerTick,0,outerTick]);
    zticks(ax,[-outerTick,0,outerTick]);
    view(ax,35,25);
    ax.Projection="orthographic";
    ax.FontName="Arial";
    ax.FontSize=10.5;
    ax.TickDir="out";
    ax.Box="off";
    title(ax,catalog.Name(k),Interpreter="none");
    xlabel(ax,"x_R"); ylabel(ax,"y_R"); zlabel(ax,"z_R");
    if k==1
        key=legend(ax,[trace rear start globe],["Trajectory","Rear arc","Initial state","Moon"], ...
            Orientation="horizontal",Box="off");
        key.Layout.Tile="north";
    end
end
epsFile=fullfile(ctx.out,"operational_spacecraft_orbits.eps");
pdfFile=fullfile(ctx.out,"operational_spacecraft_orbits.pdf");
exportJournalFigure(fig,epsFile);
% The manuscript includes the PDF directly so it can compile without EPS conversion.
print(fig,char(pdfFile),"-dpdf","-painters");
info=struct("catalog",catalog,"epsFile",epsFile,"pdfFile",pdfFile);
end
