function file=plotManuscriptDeclination(out)
% One editable manuscript schematic.
if ~isfolder(out), mkdir(out); end
outputDirectory=string(out); style=publicationPlotStyle();
fontName = style.fontName;
axisLabelFontSize = style.labelFontSize;
annotationFontSize = style.annotationFontSize;
rsoMarkerArea = 360;

backgroundColor = style.backgroundColor;
moonColor = style.moonColor;
moonEdgeColor = style.moonEdgeColor;
axisColor = style.blueColor;
projectionColor = style.grayColor;
losColor = style.magentaColor;
raColor = style.orangeColor;
decColor = style.greenColor;
sensorColor = style.redColor;
textColor = style.textColor;
labelBackgroundColor = style.labelBackgroundColor;

exportWidthInches = 6.80;
exportHeightInches = 6.80;

rightAscensionFile = fullfile(outputDirectory,"angles_only_right_ascension_geometry.eps");
declinationFile = fullfile(outputDirectory,"angles_only_declination_geometry.eps");

alpha = deg2rad(38);
delta = deg2rad(32);

%% Declination

figDec = figure("Name","Angles-only: declination", ...
    "Color",backgroundColor,"Units","inches", ...
    "Position",[8 1 exportWidthInches exportHeightInches],"Renderer","opengl");
axDec = axes(figDec,"Position",[0.06 0.06 0.88 0.88]);
hold(axDec,"on");
axis(axDec,"equal");
axis(axDec,"off");
axDec.Color = backgroundColor;
axDec.FontName = fontName;
xlim(axDec,[-1.90 1.90]);
ylim(axDec,[-1.82 1.98]);

moonRadius = 1.03;
moonCenter = [-0.72;-0.66];
sensor = moonCenter + [0;moonRadius];
projectionLength = 2.18;
projectionEnd = sensor + [projectionLength;0];
rsoPosition = projectionEnd + [0;projectionLength*tan(delta)];

circleValues = linspace(0,2*pi,500);
fill(axDec,moonCenter(1)+moonRadius*cos(circleValues), ...
    moonCenter(2)+moonRadius*sin(circleValues),moonColor, ...
    "EdgeColor",moonEdgeColor,"LineWidth",1.1);

scatter(axDec,sensor(1),sensor(2),72,"o", ...
    "MarkerFaceColor",sensorColor,"MarkerEdgeColor",backgroundColor,"LineWidth",1.0);
text(axDec,sensor(1)+0.22,sensor(2)-0.23,"Surface sensor", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin, ...
    "HorizontalAlignment","right","VerticalAlignment","top", ...
    "Clipping","off");

drawArrow2D(axDec,sensor,sensor+[0;0.92],axisColor,2.1,0.095,0.070,"-");
text(axDec,sensor(1),sensor(2)+1.08,"z_I", ...
    "Interpreter","tex","Color",axisColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold","HorizontalAlignment","center");

plot(axDec,[sensor(1),projectionEnd(1)+0.09],[sensor(2),projectionEnd(2)], ...
    "--","Color",projectionColor,"LineWidth",1.6);
plot(axDec,[projectionEnd(1),rsoPosition(1)],[projectionEnd(2)-0.09,rsoPosition(2)], ...
    ":","Color",projectionColor,"LineWidth",1.4);
text(axDec,sensor(1)+0.50*projectionLength,sensor(2)-0.24,"\rho_{xy,k}", ...
    "Interpreter","tex","Color",projectionColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");

drawArrow2D(axDec,sensor,rsoPosition,losColor,2.8,0.12,0.085,"-");
losVector = rsoPosition-sensor;
losNormal = [-losVector(2);losVector(1)]/norm(losVector);
losLabelPosition = sensor + 0.56*losVector + 0.34*losNormal;
text(axDec,losLabelPosition(1),losLabelPosition(2),"\rho_{I,k}", ...
    "Interpreter","tex","Color",losColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");

scatter(axDec,rsoPosition(1),rsoPosition(2),rsoMarkerArea,"p", ...
    "MarkerFaceColor",losColor,"MarkerEdgeColor",losColor,"LineWidth",1.2);
text(axDec,rsoPosition(1)-0.42,rsoPosition(2)+0.04,"RSO", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin, ...
    "HorizontalAlignment","right","VerticalAlignment","middle");

arcRadius = 0.78;
arcValues = linspace(0,delta,100);
arcPoints = sensor + arcRadius*[cos(arcValues);sin(arcValues)];
plot(axDec,arcPoints(1,:),arcPoints(2,:),"Color",decColor,"LineWidth",2.5);
drawArrowHead2D(axDec,arcPoints(:,end),[-sin(delta);cos(delta)],decColor,0.075,0.060);
angleLabel = sensor + 1.08*[cos(delta/2);sin(delta/2)];
text(axDec,angleLabel(1),angleLabel(2),"\delta_k", ...
    "Interpreter","tex","Color",decColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");


declinationFile=exportImageEps(axDec,declinationFile,backgroundColor);
file=string(declinationFile); close(figDec);
end

function outputFile=exportImageEps(ax,outputFile,backgroundColor)
fig = ancestor(ax,"figure");
fig.Color = backgroundColor;
fig.Units = "inches";
outputFile=exportManuscriptReviewFigure(fig,string(outputFile),fig.Position(3),fig.Position(4));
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