function journalAxes(ax)
set(ax,"FontName","Arial","FontSize",11.5,"FontWeight","normal","LineWidth",.65, ...
    "TickDir","out","Box","off","Layer","top","TickLength",[.009 .009]);
ax.Title.FontSize=12; ax.Title.FontWeight="normal";
ax.XLabel.FontSize=12; ax.YLabel.FontSize=12;
ax.XGrid="off"; ax.YGrid="off";
end