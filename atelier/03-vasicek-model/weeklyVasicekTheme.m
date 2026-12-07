function theme = weeklyVasicekTheme(fig)
% Shared colors for controls and charts. Calling this again preserves redraws.
theme=struct('Canvas',[.075 .105 .09],'Surface',[.115 .15 .13], ...
    'Input',[.16 .205 .18],'Alternate',[.14 .18 .155],'Text',[.91 .94 .90], ...
    'Muted',[.68 .75 .70],'Grid',[.34 .42 .36],'Action',[.18 .39 .30], ...
    'Observed',[.63 .77 .91],'Model',[.95 .68 .42],'Lambda',[.45 .80 .63], ...
    'Premium',[.77 .67 .89],'Reference',[.81 .80 .69]);
if nargin==0, return; end
fig.Color=theme.Canvas;
objects=findall(fig);
for k=1:numel(objects)
    item=objects(k);
    if isa(item,'matlab.ui.control.UIAxes')
        item.Color=theme.Surface; item.XColor=theme.Muted; item.YColor=theme.Muted;
        item.GridColor=theme.Grid; item.GridAlpha=.35; item.MinorGridAlpha=.15;
        item.FontSize=11; item.Title.FontSize=14; item.Title.FontWeight='bold';
        item.Title.Color=theme.Text; item.XLabel.Color=theme.Muted; item.YLabel.Color=theme.Muted;
        item.Box='off'; item.LineWidth=.7;
        colororder(item,[theme.Observed;theme.Model;theme.Lambda;theme.Premium]);
    elseif isa(item,'matlab.graphics.illustration.Legend')
        item.Color=theme.Surface; item.TextColor=theme.Text; item.Box='off'; item.FontSize=10;
    elseif isa(item,'matlab.ui.container.GridLayout')
        item.BackgroundColor=theme.Surface;
    elseif isa(item,'matlab.ui.container.Tab') || isa(item,'matlab.ui.container.Panel')
        item.BackgroundColor=theme.Surface;
        if isprop(item,'ForegroundColor'), item.ForegroundColor=theme.Text; end
    elseif isa(item,'matlab.ui.control.Table')
        item.BackgroundColor=[theme.Surface;theme.Alternate];
        if isprop(item,'FontColor'), item.FontColor=theme.Text; end
        if isprop(item,'ForegroundColor'), item.ForegroundColor=theme.Text; end
    elseif startsWith(class(item),'matlab.ui.control.')
        if isprop(item,'BackgroundColor'), item.BackgroundColor=theme.Input; end
        if isprop(item,'FontColor'), item.FontColor=theme.Text; end
        if isa(item,'matlab.ui.control.Label')
            item.FontColor=theme.Muted;
            if isprop(item,'BackgroundColor'), item.BackgroundColor=theme.Surface; end
        end
    end
    if isprop(item,'Tag')
        switch item.Tag
            case 'vasicek-canvas'
                item.BackgroundColor=theme.Canvas;
            case 'vasicek-primary'
                item.BackgroundColor=theme.Action; item.FontColor=theme.Text; item.FontWeight='bold';
            case 'vasicek-heading'
                item.FontColor=theme.Lambda;
            case {'vasicek-formula','vasicek-value'}
                item.FontColor=theme.Text;
            case 'vasicek-metric'
                item.FontColor=theme.Model; item.FontWeight='bold';
        end
    end
end
end
