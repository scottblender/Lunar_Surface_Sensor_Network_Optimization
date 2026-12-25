function exportJournalRasterEPS(fig,epsFile,previewFile,resolution)
% Keep regular-grid terrain as an image but export text and markers as
% vector objects. Rendering the entire figure at 600 DPI before embedding
% it in EPS still clipped glyphs in some MATLAB R2026a PNG exports.
arguments
    fig (1,1) matlab.ui.Figure
    epsFile (1,1) string
    previewFile (1,1) string
    resolution (1,1) double {mustBeInteger,mustBeNonnegative}=0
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
% The default writes labels independently as vectors. An explicit
% resolution exports a single high-resolution raster on a small canvas.
if resolution>0
    print(fig,char(epsFile),"-depsc","-opengl","-loose",sprintf("-r%d",resolution));
else
    print(fig,char(epsFile),"-depsc","-painters","-loose");
end
% Use a moderate resolution for the review PNG to avoid high-DPI tiling.
print(fig,char(previewFile),"-dpng","-painters","-r180");
end
