function outputFile=exportManuscriptReviewFigure(fig,outputFile,widthInches,heightInches)
% Scale legacy artwork for its actual printed placement, rather than the
% size of the source canvas. Retain already larger manually placed labels.
[folder,stem]=fileparts(string(outputFile));
placement=5.4;
if startsWith(stem,["reference_frame_","angles_only_"]), placement=2.65;
elseif stem=="geographic_design_domains", placement=4.6;
elseif stem=="Exclusion_Constraint_Schematic", placement=4.6;
end
if ~isappdata(fig,"ManuscriptTypographyFinalized") || ~getappdata(fig,"ManuscriptTypographyFinalized")
    applyManuscriptTypography(fig,string(outputFile),widthInches);
    setappdata(fig,"ManuscriptTypographyFinalized",true);
end
minimum=9.5*widthInches/placement;
% Manually positioned geographic inset is sized separately in its generator.
if stem~="geographic_design_domains"
    for obj=reshape(findall(fig,"-property","FontSize"),1,[])
        if isprop(obj,"FontUnits"), obj.FontUnits="points"; end
        obj.FontSize=max(obj.FontSize,minimum);
    end
end
stem=manuscriptFigureNames(stem);
outputFile=fullfile(folder,stem+".eps");
if stem=="Fig5"
    exportJournalRasterEPS(fig,outputFile,fullfile(folder,"review_png",stem+".png"));
    return
end
if ismember(stem,["Fig7","Fig33"])
    % These plots contain only line/box graphics. Export vector tick text
    % on the full canvas, avoiding the OpenGL EPS glyph-clipping issue.
    fig.PaperUnits="inches";
    fig.PaperSize=[widthInches heightInches];
    fig.PaperPosition=[0 0 widthInches heightInches];
    fig.PaperPositionMode="manual";
    fig.InvertHardcopy="off";
    drawnow;
    print(fig,char(outputFile),"-depsc","-painters","-loose");
else
    exportManuscriptFigure(fig,outputFile,widthInches,heightInches,false);
end
review=fullfile(folder,"review_png");
if ~isfolder(review), mkdir(review); end
print(fig,char(fullfile(review,stem+".png")),"-dpng","-r180");
end

