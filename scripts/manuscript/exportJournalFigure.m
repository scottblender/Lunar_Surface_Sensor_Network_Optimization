function file=exportJournalFigure(fig,file,terrain)
% Preserve explicit final-size layout. Export review PNG and EPS
% (terrain texture is rasterized at high resolution).
arguments
    fig (1,1) matlab.ui.Figure
    file (1,1) string
    terrain (1,1) logical=false
end
[folder,stem]=fileparts(file);
stem=manuscriptFigureNames(stem);
file=fullfile(folder,stem+".eps");
if ~isfolder(folder), mkdir(folder); end
% Lowercase panel letters required for multipart figures.
layouts=findall(fig,"Type","tiledlayout");
if ~isempty(layouts)
    ax=findall(layouts(1),"Type","axes");
    if numel(ax)>1
        tiles=arrayfun(@(a)a.Layout.Tile,ax); [~,order]=sort(tiles); ax=ax(order);
        for k=1:numel(ax)
            t=ax(k).Title; label="("+string(char(96+k))+")";
            if isempty(t.String), t.String=label; else, t.String=label+"  "+string(t.String); end
            t.FontName="Arial"; t.FontSize=12; t.FontWeight="normal";
        end
    end
end
% Consistent print-sized text in legends, colorbars and shared axis labels.
for L=reshape(layouts,1,[])
    L.XLabel.FontSize=12; L.YLabel.FontSize=12;
end
for lg=reshape(findall(fig,"Type","legend"),1,[])
    lg.FontName="Arial"; lg.FontSize=10.5;
end
for cb=reshape(findall(fig,"Type","colorbar"),1,[])
    cb.FontName="Arial"; cb.FontSize=10.5; cb.Label.FontSize=11.5;
end
drawnow;
% Prevent text from being clipped by the page edge.
set(fig,"InvertHardcopy","off");
if stem=="Fig23"
    % At 440 DPI the 7-by-8.8-inch canvas fits in a single OpenGL tile.
    exportJournalRasterEPS(fig,file,fullfile(folder,"review_png",stem+".png"),440);
    return
end
if terrain
    print(fig,char(file),"-depsc","-opengl","-r600","-loose");

else
    print(fig,char(file),"-depsc","-painters","-loose");

end
review=fullfile(folder,"review_png"); if ~isfolder(review), mkdir(review); end
print(fig,char(fullfile(review,stem+".png")),"-dpng","-r180");
end
