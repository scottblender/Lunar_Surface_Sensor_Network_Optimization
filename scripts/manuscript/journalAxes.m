function journalAxes(ax)
set(ax,"FontName","Arial","FontSize",9,"FontWeight","normal","LineWidth",.65, ...
    "TickDir","out","Box","on","Layer","top","TickLength",[.014 .014]);
ax.Title.FontSize=9.5; ax.Title.FontWeight="normal";
ax.XLabel.FontSize=9.5; ax.YLabel.FontSize=9.5;
ax.XGrid="off"; ax.YGrid="off";
end
