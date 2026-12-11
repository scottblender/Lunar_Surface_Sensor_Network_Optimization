function exportManuscriptReviewFigure(fig,outputFile,widthInches,heightInches)
% Legacy manuscript artwork: EPS for Overleaf, PNG for visual review.
exportManuscriptFigure(fig,outputFile,widthInches,heightInches,false);
[folder,stem]=fileparts(string(outputFile));
review=fullfile(folder,"review_png");
if ~isfolder(review), mkdir(review); end
print(fig,char(fullfile(review,stem+".png")),"-dpng","-r180");
end
