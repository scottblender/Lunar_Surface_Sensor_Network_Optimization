function exportJournalRasterEPS(fig,epsFile,previewFile)
% Keep regular-grid terrain as an image but export text and markers as
% vector objects. Rendering the entire figure at 600 DPI before embedding
% it in EPS still clipped glyphs in some MATLAB R2026a PNG exports.
arguments
    fig (1,1) matlab.ui.Figure
    epsFile (1,1) string
    previewFile (1,1) string
end
folder=fileparts(epsFile);
if strlength(folder)>0 && ~isfolder(folder), mkdir(folder); end
folder=fileparts(previewFile);
if strlength(folder)>0 && ~isfolder(folder), mkdir(folder); end
oldUnits=fig.Units; fig.Units="inches";
pos=fig.Position; fig.Units=oldUnits;
fig.PaperUnits="inches";
fig.PaperSize=pos(3:4);
fig.PaperPosition=[0 0 pos(3:4)];
fig.PaperPositionMode="manual"; fig.InvertHardcopy="off";
drawnow;
% Only 2-D image/line/scatter graphics use this helper. The Painters EPS
% renderer embeds the terrain image and writes the labels independently.
print(fig,char(epsFile),"-depsc","-painters","-loose");
% Use a moderate resolution for the review PNG to avoid high-DPI tiling.
print(fig,char(previewFile),"-dpng","-painters","-r180");
end
