function exportJournalRasterEPS(fig,epsFile,previewFile)
% Render a terrain figure once and embed that raster in EPS. This prevents
% individual OpenGL EPS tiles from dropping glyphs at their boundaries.
arguments
    fig (1,1) matlab.ui.Figure
    epsFile (1,1) string
    previewFile (1,1) string
end
folder=fileparts(epsFile);
if strlength(folder)>0 && ~isfolder(folder), mkdir(folder); end
folder=fileparts(previewFile);
if strlength(folder)>0 && ~isfolder(folder), mkdir(folder); end
drawnow;
exportgraphics(fig,previewFile,"Resolution",600,"BackgroundColor","white");
[rgb,map]=imread(previewFile);
if ~isempty(map)
    rgb=im2uint8(ind2rgb(rgb,map));
elseif size(rgb,3)==1
    rgb=repmat(rgb,1,1,3);
end
% Keep the intended physical width and the rendered artwork's aspect ratio.
oldUnits=fig.Units; fig.Units="inches"; pos=fig.Position; fig.Units=oldUnits;
w=pos(3); h=w*size(rgb,1)/size(rgb,2);
rasterFig=figure("Visible","off","Color","white","Units","inches", ...
    "Position",[1 1 w h],"PaperUnits","inches","PaperSize",[w h], ...
    "PaperPosition",[0 0 w h],"PaperPositionMode","manual","InvertHardcopy","off");
cleanup=onCleanup(@()close(rasterFig)); %#ok<NASGU>
ax=axes(rasterFig,"Units","normalized","Position",[0 0 1 1]);
image(ax,rgb);
axis(ax,"off");
ax.XLim=[0.5 size(rgb,2)+0.5]; ax.YLim=[0.5 size(rgb,1)+0.5];
ax.YDir="reverse"; ax.Position=[0 0 1 1];
drawnow;
print(rasterFig,char(epsFile),"-depsc","-painters","-r600","-loose");
end
