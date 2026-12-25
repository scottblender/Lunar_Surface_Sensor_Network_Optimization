function plotInfo=plotManuscriptRsoPopulation(ctx)
% PLOTPOPULATION - Plot separated design RSO trajectories in MCMF.

style = publicationPlotStyle();
a=load(ctx.study.config.masterDatabaseFile,"database"); database=a.database;
outputDirectory=ctx.out;
if ~isfolder(outputDirectory), mkdir(outputDirectory); end

times = double(database.truth.times(:));
if isfield(database.truth,"stateHistories"), statesMci=double(database.truth.stateHistories);
else, statesMci=double(database.truth.optimizationStateHistories); times=double(database.tracking.times(:)); end
numberOfObjects = size(statesMci,3);
assert(size(statesMci,1)==6 && size(statesMci,2)==numel(times), ...
    "Truth-state history dimensions are inconsistent.");

moonRadiusKm = double(database.config.moon.radiusKm);
theta0Rad = double(database.config.moon.theta0Rad);
angularRateRadS = 2*pi/double(database.config.moon.siderealPeriodSeconds);

% Use one smoothly sampled orbital period per target
% per object, rather than overlapping revolutions across the full campaign.
moonMu = double(database.config.moon.muKm3S2);
numberOfSamples = 501;
positionsMcmfKm = zeros(3,numberOfSamples,numberOfObjects);
periods = zeros(numberOfObjects,1);
for objectIndex = 1:numberOfObjects
    initialState = statesMci(:,1,objectIndex);
    radius = norm(initialState(1:3));
    energy = dot(initialState(4:6),initialState(4:6))/2-moonMu/radius;
    assert(energy<0,"The orbit-family display requires bound lunar orbits.");
    semiMajorAxis = -moonMu/(2*energy);
    periods(objectIndex) = 2*pi*sqrt(semiMajorAxis^3/moonMu);
    elapsedTimes = linspace(0,periods(objectIndex),numberOfSamples).';
    [~,states] = orbitDynamics.propagateLunarOrbit( ...
        initialState,elapsedTimes,"moonMu",moonMu);
    for sampleIndex = 1:numberOfSamples
        rotatingState = referenceFrames.moonRotating(states(sampleIndex,:).', ...
            times(1)+elapsedTimes(sampleIndex),theta0Rad,angularRateRadS,"fromInertial");
        positionsMcmfKm(:,sampleIndex,objectIndex) = rotatingState(1:3);
    end
end

scaleKm = 1e3;
positions = positionsMcmfKm/scaleKm;
moonRadius = moonRadiusKm/scaleKm;

numberOfColumns = min(4,numberOfObjects);
numberOfRows = ceil(numberOfObjects/numberOfColumns);

outerMargin = 0.6;
figureWidth = 2.9*numberOfColumns+2*outerMargin;
figureHeight = 3.2*numberOfRows+2*outerMargin;
fig = figure("Name","Design RSO family in MCMF", ...
    "Color",style.backgroundColor,"Units","inches", ...
    "Position",[1 1 figureWidth figureHeight],"Renderer","opengl");
% Fixed inner boxes preserve the trajectory area independently of tick extents.
% The physical cell geometry is identical for every object.
cellWidth = (figureWidth-2*outerMargin)/numberOfColumns;
cellHeight = (figureHeight-2*outerMargin)/numberOfRows;
plotSide = 0.65*min(cellWidth,cellHeight);

[sx,sy,sz] = sphere(36);

% Use the bottom-left tile as the single labeled coordinate reference.
representativeObjectIndex = (numberOfRows-1)*numberOfColumns+1;

for objectIndex = 1:numberOfObjects
    column = mod(objectIndex-1,numberOfColumns);
    row = floor((objectIndex-1)/numberOfColumns);
    left = outerMargin + column*cellWidth + (cellWidth-plotSide)/2;
    bottom = outerMargin + (numberOfRows-row-1)*cellHeight + 0.22*cellHeight;
    ax = axes(fig,"Units","inches", ...
        "Position",[left bottom plotSide plotSide], ...
        "PositionConstraint","innerposition");
    ax.Tag = "designRsoTrajectory";
    hold(ax,"on");

    surf(ax,moonRadius*sx,moonRadius*sy,moonRadius*sz, ...
        "FaceColor",style.moonColor,"EdgeColor","none", ...
        "FaceAlpha",0.82);

    trajectory = positions(:,:,objectIndex);
    plot3(ax,trajectory(1,:),trajectory(2,:),trajectory(3,:), ...
        "-","Color",style.blueColor,"LineWidth",1.8);
    scatter3(ax,trajectory(1,1),trajectory(2,1),trajectory(3,1),24, ...
        style.redColor,"filled","MarkerEdgeColor",[1 1 1], ...
        "LineWidth",0.45);

    % Equal-sized plot boxes, with independent limits to reveal each orbit.
    localLimit = 1.08*max(moonRadius,max(abs(trajectory),[],"all"));
    xlim(ax,[-localLimit localLimit]);
    ylim(ax,[-localLimit localLimit]);
    zlim(ax,[-localLimit localLimit]);
    daspect(ax,[1 1 1]);
    pbaspect(ax,[1 1 1]);
    ax.CameraViewAngleMode = "auto";
    ax.Projection = "orthographic";
    grid(ax,"off");
    box(ax,"off");
    view(ax,35,25);


    ax.FontName = style.fontName;
    ax.FontSize = style.manuscriptFontSize*figureWidth/style.manuscriptWidthInches;
    ax.FontWeight = "bold";
    ax.LineWidth = 0.75;
    ax.TickDir = "out";

    % A positive scale tick on each axis is sufficient for the symmetric
    % cube; avoid six repeated, rotated numbers surrounding every orbit.
    tickLimit = 0.80*localLimit;
    xticks(ax,tickLimit);
    yticks(ax,tickLimit);
    zticks(ax,tickLimit);
    ax.XTickLabelRotation = 0;
    ax.YTickLabelRotation = 0;
    ax.ZTickLabelRotation = 0;
    xtickformat(ax,"%.1f");
    ytickformat(ax,"%.1f");
    ztickformat(ax,"%.1f");
    ax.XAxis.Exponent = 0;
    ax.YAxis.Exponent = 0;
    ax.ZAxis.Exponent = 0;

    if objectIndex == representativeObjectIndex
        ylabel(ax,"y_R (10^{3} km)");
        zlabel(ax,"z_R (10^{3} km)");
        ax.YLabel.FontSize = 24;
        ax.ZLabel.FontSize = 24;
        ax.YLabel.FontWeight = "bold";
        ax.ZLabel.FontWeight = "bold";
    else
        xlabel(ax,"");
        ylabel(ax,"");
        zlabel(ax,"");
    end

    if ~isempty(ax.Toolbar), ax.Toolbar.Visible = "off"; end
end

% Anchor the x label to the figure so 3-D axis placement cannot push it
% outside the left edge of the EPS canvas.
annotation(fig,"textbox", ...
    [outerMargin/figureWidth 0.022 cellWidth/figureWidth 0.027], ...
    String="x_R (10^{3} km)",Interpreter="tex", ...
    FontName=style.fontName,FontSize=24,FontWeight="bold", ...
    HorizontalAlignment="center",VerticalAlignment="middle", ...
    LineStyle="none",Margin=0);

outputFile = fullfile(outputDirectory,"design_rso_family_mcrf_3d.eps");
% Preserve the explicitly tuned RSO-family typography during EPS export.
setappdata(fig,"ManuscriptTypographyFinalized",true);
outputFile=exportManuscriptReviewFigure(fig,string(outputFile),figureWidth,figureHeight);

plotInfo = struct();
plotInfo.figure = [];
plotInfo.outputFile = string(outputFile);
plotInfo.numberOfObjects = numberOfObjects;
plotInfo.frame = "MCMF";
plotInfo.periodHours = periods/3600;
plotInfo.displayInterval = "one orbital period per RSO";
plotInfo.layout = [numberOfRows numberOfColumns];

fprintf("Design-RSO MCMF family subplot figure:\n  %s\n",outputFile); close(fig);
end
