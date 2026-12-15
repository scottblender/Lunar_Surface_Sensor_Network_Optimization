function file=plotManuscriptSensorCenteredFrame(out)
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

%% Sensor-centered ENU figure

figSensor = figure("Name","Reference frames: local ENU", ...
    "Color",backgroundColor,"Units","inches", ...
    "Position",[8 1 exportWidthInches exportHeightInches],"Renderer","opengl");
axSensor = axes(figSensor,"Position",[0.06 0.06 0.88 0.88]);
hold(axSensor,"on");
axis(axSensor,"equal");
axis(axSensor,"off");
axSensor.Color = backgroundColor;
xlim(axSensor,[-1.35 1.35]);
ylim(axSensor,[-0.55 1.55]);

localMoonRadius = 1.22;
localMoonCenter = [0;-1.14];
fill(axSensor,localMoonCenter(1)+localMoonRadius*cos(circleAngle), ...
    localMoonCenter(2)+localMoonRadius*sin(circleAngle),moonColor, ...
    "EdgeColor",moonEdgeColor,"LineWidth",1.0);

sensorPosition = [0;localMoonCenter(2)+localMoonRadius];
scatter(axSensor,sensorPosition(1),sensorPosition(2),62,"o", ...
    "MarkerFaceColor",sensorColor,"MarkerEdgeColor",backgroundColor,"LineWidth",1.0);
text(axSensor,sensorPosition(1)-0.12,sensorPosition(2)-0.16,"Surface sensor", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin, ...
    "HorizontalAlignment","right","VerticalAlignment","top");

plot(axSensor,[localMoonCenter(1),sensorPosition(1)], ...
    [localMoonCenter(2),sensorPosition(2)],":", ...
    "Color",style.grayColor,"LineWidth",1.1);
text(axSensor,sensorPosition(1)+0.08,sensorPosition(2)-0.43,"r_{s,R}", ...
    "Interpreter","tex","Color",style.grayColor,"FontName",fontName, ...
    "FontSize",annotationFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin);

E = [1;0];
N = [-0.72;0.55]; N = N/norm(N);
U = [0;1];
localAxisLength = 0.58;

drawArrow2D(axSensor,sensorPosition,sensorPosition+localAxisLength*E, ...
    eastColor,2.2,0.070,0.058,"-");
drawArrow2D(axSensor,sensorPosition,sensorPosition+localAxisLength*N, ...
    northColor,2.2,0.070,0.058,"-");
drawArrow2D(axSensor,sensorPosition,sensorPosition+localAxisLength*U, ...
    upColor,2.2,0.070,0.058,"-");

text(axSensor,sensorPosition(1)+0.70,sensorPosition(2),"E", ...
    "Color",eastColor,"FontName",fontName,"FontSize",axisLabelFontSize,"FontWeight","bold");
text(axSensor,sensorPosition(1)+0.70*N(1),sensorPosition(2)+0.70*N(2),"N", ...
    "Color",northColor,"FontName",fontName,"FontSize",axisLabelFontSize,"FontWeight","bold");
text(axSensor,sensorPosition(1),sensorPosition(2)+0.70,"U", ...
    "Color",upColor,"FontName",fontName,"FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "HorizontalAlignment","center");

rsoPosition = [0.95;1.15];
drawArrow2D(axSensor,sensorPosition,rsoPosition,relativePositionColor,2.4,0.095,0.065,"-");
scatter(axSensor,rsoPosition(1),rsoPosition(2),rsoMarkerArea,"p", ...
    "MarkerFaceColor",relativePositionColor,"MarkerEdgeColor",relativePositionColor,"LineWidth",1.2);
text(axSensor,rsoPosition(1)+0.12,rsoPosition(2)+0.04,"RSO", ...
    "Color",textColor,"FontName",fontName,"FontSize",annotationFontSize, ...
    "FontWeight","bold","BackgroundColor",labelBackgroundColor, ...
    "Margin",style.labelMargin);

rho = rsoPosition-sensorPosition;
rhoNormal = [-rho(2);rho(1)]/norm(rho);
rhoLabel = sensorPosition + 0.58*rho + 0.10*rhoNormal;
text(axSensor,rhoLabel(1),rhoLabel(2),"\rho_R", ...
    "Interpreter","tex","Color",relativePositionColor,"FontName",fontName, ...
    "FontSize",axisLabelFontSize,"FontWeight","bold", ...
    "BackgroundColor",labelBackgroundColor,"Margin",style.labelMargin, ...
    "HorizontalAlignment","center");


sensorCenteredFile=exportManuscriptReviewFigure(figSensor,string(sensorCenteredFile),exportWidthInches,exportHeightInches);
file=string(sensorCenteredFile); close(figSensor);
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
