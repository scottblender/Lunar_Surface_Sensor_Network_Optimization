function [fig,layout]=journalFigure(rows,cols,width,height)
% Fixed final-size canvas. No automatic font scaling or bolding.
fig=figure("Visible","off","Color","w","Units","inches","Position",[1 1 width height], ...
    "PaperUnits","inches","PaperSize",[width height],"PaperPosition",[0 0 width height], ...
    "PaperPositionMode","manual","InvertHardcopy","off");
layout=tiledlayout(fig,rows,cols,"TileSpacing","compact","Padding","loose");
end
