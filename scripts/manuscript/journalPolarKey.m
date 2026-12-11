function journalPolarKey(fig)
% Independent keys; latitude rings are 30 and 60 degrees.
blue=interp1([0 .25 .5 .75 1],[.91 .95 .99;.67 .81 .91;.30 .60 .79;.10 .38 .65;.03 .19 .38],linspace(0,1,101));
a=axes(fig,Units="normalized",Position=[.13 .065 .33 .022]); imagesc(a,[0 100],[0 1],linspace(0,100,101)); colormap(a,blue);
set(a,YTick=[],XTick=0:25:100,FontName="Arial",FontSize=10,TickDir="out",Box="off"); title(a,"Selection frequency (%)",FontSize=10,FontWeight="normal");
b=axes(fig,Units="normalized",Position=[.57 .065 .30 .022]); imagesc(b,[-10 12],[0 1],linspace(-10,12,101)); colormap(b,repmat(linspace(.22,.92,101).',1,3));
set(b,YTick=[],XTick=[-10 0 10],FontName="Arial",FontSize=10,TickDir="out",Box="off"); title(b,"Elevation (km)",FontSize=10,FontWeight="normal");
end