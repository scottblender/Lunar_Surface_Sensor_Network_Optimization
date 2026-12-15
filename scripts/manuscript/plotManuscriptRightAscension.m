function file=plotManuscriptRightAscension(out)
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

%% Right ascension

figRa = figure("Name","Angles-only: right ascension", ...
    "Color",backgroundColor,"Units","inches", ...
    "Position",[1 1 exportWidthInches exportHeightInches],"Renderer","opengl");
axRa = axes(figRa,"Position",[0.06 0.06 0.88 0.88]);
hold(axRa,"on");
axis(axRa,"equal");
axis(axRa,"off");
axRa.Color = backgroundColor;
axRa.FontName = fontName;
xlim(axRa,[-1.25 1.55]);
ylim(axRa,[-1.10 1.55]);

sensor = [-0.58;-0.48];
axisLength = 1.35;
projectionLength = 2.05;
projectionEnd = sensor + projectionLength*[cos(alpha);sin(alpha)];

scatter(axRa,sensor(1),sensor(2),70,"o", ...
    "MarkerFaceColor",sensorColor,"MarkerEdgeColor",backgroundColor, ...
    "LineWidth",1.0);
text(axRa,sensor(1)-0.10,sensor(2)-0.24,"Surface sensor", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin, ...
    "HorizontalAlignment","center","VerticalAlignment","top", ...
    "Clipping","off");

drawArrow2D(axRa,sensor,sensor+[axisLength;0],axisColor,2.1,0.095,0.070,"-");
drawArrow2D(axRa,sensor,sensor+[0;axisLength],axisColor,2.1,0.095,0.070,"-");
text(axRa,sensor(1)+axisLength+0.15,sensor(2),"x_I", ...
    "Interpreter","tex","Color",axisColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold");
text(axRa,sensor(1),sensor(2)+axisLength+0.15,"y_I", ...
    "Interpreter","tex","Color",axisColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "HorizontalAlignment","center");

drawArrow2D(axRa,sensor,projectionEnd,projectionColor,2.6,0.12,0.085,"-");
normal = [-sin(alpha);cos(alpha)];
labelPosition = sensor + 0.54*projectionLength*[cos(alpha);sin(alpha)] + 0.36*normal;
text(axRa,labelPosition(1),labelPosition(2),"\rho_{xy,k}", ...
    "Interpreter","tex","Color",projectionColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");

scatter(axRa,projectionEnd(1),projectionEnd(2),rsoMarkerArea,"p", ...
    "MarkerFaceColor",losColor,"MarkerEdgeColor",losColor,"LineWidth",1.2);
text(axRa,projectionEnd(1),projectionEnd(2)+0.19,"RSO projection", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin, ...
    "HorizontalAlignment","center","VerticalAlignment","bottom");

arcRadius = 0.67;
arcValues = linspace(0,alpha,100);
arcPoints = sensor + arcRadius*[cos(arcValues);sin(arcValues)];
plot(axRa,arcPoints(1,:),arcPoints(2,:),"Color",raColor,"LineWidth",2.5);
drawArrowHead2D(axRa,arcPoints(:,end),[-sin(alpha);cos(alpha)],raColor,0.075,0.060);
angleLabel = sensor + 0.94*[cos(alpha/2);sin(alpha/2)];
text(axRa,angleLabel(1),angleLabel(2),"\alpha_k", ...
    "Interpreter","tex","Color",raColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");


rightAscensionFile=exportImageEps(axRa,rightAscensionFile,backgroundColor);
file=string(rightAscensionFile); close(figRa);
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
