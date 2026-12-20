function aasExport(fig,out,number,raster)
% Full paper box, identical EPS and PNG geometry. Only terrain and images need rasterization.
if nargin<4, raster=false; end
clean=onCleanup(@()close(fig));
stem="AAS"+number;
fig.Color="w"; fig.InvertHardcopy="off"; fig.Units="inches";
fig.PaperUnits="inches"; fig.PaperSize=fig.Position(3:4);
fig.PaperPosition=[0 0 fig.Position(3:4)]; fig.PaperPositionMode="manual";
drawnow;
file=char(fullfile(out,stem+".eps"));
if raster
    print(fig,file,"-depsc","-opengl","-r600","-loose");
else
    print(fig,file,"-depsc","-painters","-loose");
end
print(fig,char(fullfile(out,"review_png",stem+".png")),"-dpng","-r180");
end
