function ui = YieldCurvePanel(parent,dataDir)
% Animated US Treasury yield curve, shown as a tab of the course dashboard.
ids={'TB3MS','GS2','GS5','GS10','GS30'}; labels={'3M','2Y','5Y','10Y','30Y'};
mats=[0.25 2 5 10 30]; speeds=[0.5 1 2 4];
data=[];
for k=1:numel(ids)
    T=readtable(fullfile(dataDir,[ids{k},'.csv']),'TreatAsMissing','.');
    T.Properties.VariableNames={'Date',ids{k}}; T.Date=datetime(T.Date);
    T=table2timetable(T);
    if isempty(data), data=T; else, data=synchronize(data,T,'union'); end
end
data=data(data.Date>=datetime(1982,1,1),:);
Y=data{:,ids}; dates=data.Date;
last=find(all(~isnan(Y),2),1,'last'); Y=Y(1:last,:); dates=dates(1:last);

layout=uigridlayout(parent,[2 1]); layout.RowHeight={36,'1x'};
bar=uigridlayout(layout,[1 4]); bar.Padding=[0 0 0 0]; bar.ColumnWidth={90,'1x',110,80};
playButton=uibutton(bar,'state','Text','Play','ValueChangedFcn',@play);
slider=uislider(bar,'Limits',[1 last],'Value',last,'MajorTicks',[],'MinorTicks',[], ...
    'ValueChangingFcn',@(~,event) draw(event.Value),'ValueChangedFcn',@(~,event) draw(event.Value));
dateLabel=uilabel(bar,'Text','','FontWeight','bold','HorizontalAlignment','center');
speed=uidropdown(bar,'Items',{'0.5x','1x','2x','4x'},'ItemsData',1:4,'Value',2);

ax=uiaxes(layout); grid(ax,'on');
curve=plot(ax,mats,Y(last,:),'o-','LineWidth',2.5);
ax.XTick=mats; ax.XTickLabel=labels; ax.XLim=[0 31];
ax.YLim=[0 max(Y(:))*1.05]; grid(ax,'on');
xlabel(ax,'Maturity'); ylabel(ax,'Yield (%)');
draw(last);
ui=struct('Axes',ax,'Slider',slider,'PlayButton',playButton,'Draw',@draw);

    function draw(value)
        i=min(last,max(1,round(value)));
        curve.YData=Y(i,:);
        dateLabel.Text=char(dates(i),'MMM yyyy');
        title(ax,sprintf('US Treasury yield curve | 10Y-3M: %.2f pp | 10Y-2Y: %.2f pp', ...
            Y(i,4)-Y(i,1),Y(i,4)-Y(i,2)));
    end

    function play(~,~)
        if ~playButton.Value, playButton.Text='Play'; return; end
        playButton.Text='Pause';
        if round(slider.Value)>=last, slider.Value=1; end
        while isvalid(playButton) && playButton.Value && round(slider.Value)<last
            slider.Value=round(slider.Value)+1;
            draw(slider.Value); drawnow;
            pause(0.12/speeds(speed.Value));
        end
        if isvalid(playButton), playButton.Value=false; playButton.Text='Play'; end
    end
end