function files=plotManuscriptExclusion(out)
outputDirectory=string(out); style=publicationPlotStyle();
if ~isfolder(out), mkdir(out); end
% DRAWEXCLUSIONGEOMETRY - Plot Sun/Earth occultation and sensor keep-out geometry.
% The shaded gray cone shows physical occultation; pale orange adds the
% prescribed keep-out region. Angles are measured from the body-center ray.
fontName = style.fontName;
objectFontSize = 15;
angleFontSize = 15;
labelBackgroundColor = [1 1 1];
labelMargin = 2.0;
backgroundColor = style.backgroundColor;
textColor = style.textColor;

sensorColor = style.redColor;
targetColor = style.magentaColor;
bodyColor = [0.83 0.84 0.86];
occultationColor = style.grayColor;
minimumAngleColor = style.orangeColor;
targetAngleColor = style.blueColor;
lineOfSightColor = style.blueColor;
bodyDirectionColor = [0.62 0.62 0.64];
% Use opaque, print-safe pale fills instead of alpha-dependent EPS fills.
occultationShade = [0.94 0.94 0.95];
exclusionShade = [0.99 0.95 0.89];

sensor = [-2.20,-0.05];
body = [0.85,-0.05];
bodyRadius = 0.58;
bodyRange = norm(body-sensor);
thetaOcc = asin(bodyRadius/bodyRange);
thetaMin = deg2rad(20);
thetaRequired = max(thetaOcc,thetaMin);
thetaTarget = thetaRequired + deg2rad(10);
targetRange = 3.75;
target = sensor + targetRange*[cos(thetaTarget),sin(thetaTarget)];

figureWidth = 7.0;
figureHeight = 4.4;
fig = figure("Name","Celestial-body exclusion constraint", ...
    "Color",backgroundColor,"Units","inches", ...
    "Position",[1 1 figureWidth figureHeight],"Renderer","opengl");
ax = axes(fig,"Units","normalized","Position",[0.045 0.07 0.91 0.87]);
hold(ax,"on");
axis(ax,"equal");
axis(ax,"off");
ax.Color = backgroundColor;

% Draw exclusion regions first so boundaries and the LOS remain crisp.
sectorRadius = 3.75;
occultationAngles = linspace(-thetaOcc,thetaOcc,240);
patch(ax,[sensor(1),sensor(1)+sectorRadius*cos(occultationAngles),sensor(1)], ...
    [sensor(2),sensor(2)+sectorRadius*sin(occultationAngles),sensor(2)], ...
    occultationShade,"EdgeColor","none");
if thetaRequired > thetaOcc
    for signValue = [-1 1]
        excludedAngles = linspace(signValue*thetaOcc, ...
            signValue*thetaRequired,160);
        patch(ax,[sensor(1),sensor(1)+sectorRadius*cos(excludedAngles),sensor(1)], ...
            [sensor(2),sensor(2)+sectorRadius*sin(excludedAngles),sensor(2)], ...
            exclusionShade,"EdgeColor","none");
    end
end

% Body, center ray, occultation tangents, and keep-out boundaries.
bodyAngle = linspace(0,2*pi,300);
fill(ax,body(1)+bodyRadius*cos(bodyAngle), ...
    body(2)+bodyRadius*sin(bodyAngle),bodyColor, ...
    "EdgeColor",style.moonEdgeColor,"LineWidth",1.0);
plot(ax,[sensor(1),body(1)],[sensor(2),body(2)], ...
    ":","Color",bodyDirectionColor,"LineWidth",1.0);

boundaryLength = 3.75;
for signValue = [-1 1]
    pointOcc = sensor + boundaryLength* ...
        [cos(signValue*thetaOcc),sin(signValue*thetaOcc)];
    plot(ax,[sensor(1),pointOcc(1)],[sensor(2),pointOcc(2)], ...
        ":","Color",occultationColor,"LineWidth",1.0);
    pointMin = sensor + boundaryLength* ...
        [cos(signValue*thetaRequired),sin(signValue*thetaRequired)];
    plot(ax,[sensor(1),pointMin(1)],[sensor(2),pointMin(2)], ...
        "--","Color",minimumAngleColor,"LineWidth",1.5);
end

% An unobstructed target LOS is the primary line in the schematic.
plot(ax,[sensor(1),target(1)],[sensor(2),target(2)], ...
    "-","Color",lineOfSightColor,"LineWidth",2.0);
plot(ax,sensor(1),sensor(2),"o","MarkerSize",8, ...
    "MarkerFaceColor",sensorColor,"MarkerEdgeColor",backgroundColor, ...
    "LineWidth",0.8);
plot(ax,target(1),target(2),"p","MarkerSize",11, ...
    "MarkerFaceColor",targetColor,"MarkerEdgeColor",targetColor, ...
    "LineWidth",0.9);

% Disjoint annotation arcs measured from the body-center reference ray.
drawAngleArc(ax,sensor,0,thetaOcc,0.77,occultationColor,1.3);
drawAngleArc(ax,sensor,0,thetaRequired,1.44,minimumAngleColor,1.5);
drawAngleArc(ax,sensor,0,thetaTarget,2.05,targetAngleColor,1.7);

% Use consistent object-label typography and unobstructed placements.
text(ax,-2.66,-0.61,"Surface sensor", ...
    "Color",textColor,"FontName",fontName,"FontSize",objectFontSize, ...
    "FontWeight","bold","HorizontalAlignment","left", ...
    "VerticalAlignment","top", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);
text(ax,target(1)+0.13,target(2)+0.02,"RSO", ...
    "Color",textColor,"FontName",fontName,"FontSize",objectFontSize, ...
    "FontWeight","bold","HorizontalAlignment","left", ...
    "VerticalAlignment","middle", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);
text(ax,body(1),body(2)-bodyRadius-0.27,"Celestial body {\it b}", ...
    "Interpreter","tex","Color",textColor,"FontName",fontName, ...
    "FontSize",objectFontSize,"FontWeight","bold", ...
    "HorizontalAlignment","center","VerticalAlignment","middle", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);

% Separate mathematical labels from both one another and the plotted rays.
text(ax,-1.42,-0.47,"\theta_{occ,b}", ...
    "Interpreter","tex","Color",occultationColor, ...
    "FontName",fontName,"FontWeight","bold", ...
    "FontSize",angleFontSize,"HorizontalAlignment","center", ...
    "VerticalAlignment","middle", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);
text(ax,-1.18,0.84,"\theta_{min,b}", ...
    "Interpreter","tex","Color",minimumAngleColor, ...
    "FontName",fontName,"FontWeight","bold", ...
    "FontSize",angleFontSize,"HorizontalAlignment","center", ...
    "VerticalAlignment","middle", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);
text(ax,-0.35,1.48,"\theta_b", ...
    "Interpreter","tex","Color",targetAngleColor, ...
    "FontName",fontName,"FontWeight","bold", ...
    "FontSize",angleFontSize,"HorizontalAlignment","center", ...
    "VerticalAlignment","middle", ...
    "BackgroundColor",labelBackgroundColor,"Margin",labelMargin);

xlim(ax,[-3.00 2.65]);
ylim(ax,[-1.50 2.35]);
ax.LooseInset = max(ax.TightInset,0.005);

outputFile = fullfile(outputDirectory,"Exclusion_Constraint_Schematic.eps");
fig.InvertHardcopy = "off";
fig.PaperUnits = "inches";
fig.PaperSize = [figureWidth figureHeight];
fig.PaperPosition = [0 0 figureWidth figureHeight];
fig.PaperPositionMode = "manual";
drawnow;
setappdata(fig,"ManuscriptTypographyFinalized",true);
outputFile=exportManuscriptReviewFigure(fig,string(outputFile),figureWidth,figureHeight);

fprintf("Saved exclusion-constraint schematic:\n  %s\n",outputFile);
files = string(outputFile); close(fig);
end


function exportImageEps(ax,outputFile,backgroundColor)
fig = ancestor(ax,"figure");
fig.Color = backgroundColor;
fig.Units = "inches";
exportManuscriptReviewFigure(fig,string(outputFile),fig.Position(3),fig.Position(4));
end

function drawArrow2D(ax,startPoint,endPoint,color,lineWidth,headLength,headWidth,lineStyle)
vector = endPoint-startPoint;
unitVector = vector/norm(vector);
normalVector = [-unitVector(2);unitVector(1)];
shaftEnd = endPoint-headLength*unitVector;
plot(ax,[startPoint(1) shaftEnd(1)],[startPoint(2) shaftEnd(2)], ...
    "LineStyle",lineStyle,"Color",color,"LineWidth",lineWidth);
headPoints = [endPoint,shaftEnd+headWidth*normalVector,shaftEnd-headWidth*normalVector];
patch(ax,headPoints(1,:),headPoints(2,:),color,"EdgeColor",color);
end

function drawArrowHead2D(ax,tip,tangent,color,headLength,headWidth)
tangent = tangent/norm(tangent);
normalVector = [-tangent(2);tangent(1)];
base = tip-headLength*tangent;
headPoints = [tip,base+headWidth*normalVector,base-headWidth*normalVector];
patch(ax,headPoints(1,:),headPoints(2,:),color,"EdgeColor",color);
end

function drawAngleArc(ax,origin,startAngle,endAngle,radius,lineColor,lineWidth)
angleSamples = linspace(startAngle,endAngle,120);
plot(ax,origin(1)+radius*cos(angleSamples),origin(2)+radius*sin(angleSamples), ...
    "-","Color",lineColor,"LineWidth",lineWidth);
end
