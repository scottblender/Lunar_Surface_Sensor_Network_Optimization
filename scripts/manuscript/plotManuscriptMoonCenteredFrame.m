function file=plotManuscriptMoonCenteredFrame(out)
% One editable manuscript schematic.
if ~isfolder(out), mkdir(out); end
outputDirectory=string(out); style=publicationPlotStyle();
fontName = style.fontName;
axisLabelFontSize = 16;
annotationFontSize = 13;
rsoMarkerArea = 360;
backgroundColor = style.backgroundColor;
textColor = style.textColor;
labelBackgroundColor = style.labelBackgroundColor;
moonColor = style.moonColor;
moonEdgeColor = style.moonEdgeColor;
mciColor = style.blueColor;
mrColor = style.orangeColor;
angleColor = [0.66 0.45 0.00];
eastColor = style.greenColor;
northColor = style.blueColor;
upColor = style.orangeColor;
relativePositionColor = style.magentaColor;
sensorColor = style.redColor;

exportWidthInches = 6.50;
exportHeightInches = 6.50;

moonCenteredFile = fullfile(outputDirectory,"reference_frame_moon_centered.eps");
sensorCenteredFile = fullfile(outputDirectory,"reference_frame_sensor_centered.eps");

circleAngle = linspace(0,2*pi,500);
theta = deg2rad(35);

%% Moon-centered MCI / MCMF figure

figMoon = figure("Name","Reference frames: MCI and MCMF", ...
    "Color",backgroundColor,"Units","inches", ...
    "Position",[1 1 exportWidthInches exportHeightInches],"Renderer","opengl");
axMoon = axes(figMoon,"Position",[0.06 0.06 0.88 0.88]);
hold(axMoon,"on");
axis(axMoon,"equal");
axis(axMoon,"off");
axMoon.Color = backgroundColor;
xlim(axMoon,[-1.35 1.35]);
ylim(axMoon,[-1.35 1.35]);

origin = [0;-0.05];
moonRadius = 0.72;
fill(axMoon,origin(1)+moonRadius*cos(circleAngle), ...
    origin(2)+moonRadius*sin(circleAngle),moonColor, ...
    "EdgeColor",moonEdgeColor,"LineWidth",1.0);

axisLength = 1.08;
xI = [1;0];
yI = [0;1];
xR = [cos(theta);sin(theta)];
yR = [-sin(theta);cos(theta)];

drawArrow2D(axMoon,origin,origin+axisLength*xI,mciColor,2.2,0.085,0.065,"-");
drawArrow2D(axMoon,origin,origin+axisLength*yI,mciColor,2.2,0.085,0.065,"-");
drawArrow2D(axMoon,origin,origin+axisLength*xR,mrColor,2.2,0.085,0.065,"--");
drawArrow2D(axMoon,origin,origin+axisLength*yR,mrColor,2.2,0.085,0.065,"--");

text(axMoon,origin(1)+1.20,origin(2),"x_I", ...
    "Interpreter","tex","Color",mciColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold","HorizontalAlignment","center");
text(axMoon,origin(1),origin(2)+1.20,"y_I", ...
    "Interpreter","tex","Color",mciColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold","HorizontalAlignment","center");
text(axMoon,origin(1)+1.21*xR(1),origin(2)+1.21*xR(2),"x_R", ...
    "Interpreter","tex","Color",mrColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold","HorizontalAlignment","center");
text(axMoon,origin(1)+1.21*yR(1),origin(2)+1.21*yR(2),"y_R", ...
    "Interpreter","tex","Color",mrColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold","HorizontalAlignment","center");

plot(axMoon,origin(1),origin(2),"o","MarkerSize",9, ...
    "MarkerFaceColor",backgroundColor,"MarkerEdgeColor",textColor,"LineWidth",1.1);
plot(axMoon,origin(1),origin(2),".","Color",textColor,"MarkerSize",11);
text(axMoon,origin(1)-0.08,origin(2)-0.13,"z_I=z_R", ...
    "Interpreter","tex","Color",textColor,"FontName",fontName, ...
    "FontSize",annotationFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","right","VerticalAlignment","top");

angleRadius = 0.37;
angleValues = linspace(0,theta,100);
anglePoints = origin + angleRadius*[cos(angleValues);sin(angleValues)];
plot(axMoon,anglePoints(1,:),anglePoints(2,:),"Color",angleColor,"LineWidth",2.0);
drawArrowHead2D(axMoon,anglePoints(:,end),[-sin(theta);cos(theta)],angleColor,0.065,0.055);
angleLabel = origin + 0.49*[cos(theta/2);sin(theta/2)] + [0.16;0];
text(axMoon,angleLabel(1),angleLabel(2),"\theta(t)", ...
    "Interpreter","tex","Color",angleColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");


moonCenteredFile=exportManuscriptReviewFigure(figMoon,string(moonCenteredFile),exportWidthInches,exportHeightInches);
file=string(moonCenteredFile); close(figMoon);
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
