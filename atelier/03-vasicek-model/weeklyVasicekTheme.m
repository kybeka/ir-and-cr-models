function theme = weeklyVasicekTheme(fig)
% Shared colors for controls and charts. Calling this again preserves redraws.
theme=struct('Canvas',[.110 .110 .129],'Surface',[.149 .149 .176], ...
    'Input',[.188 .188 .224],'Alternate',[.165 .165 .192],'Text',[.925 .925 .945], ...
    'Muted',[.66 .66 .71],'Grid',[.30 .30 .35],'Action',[.655 .545 .980], ...
    'Violet',[.655 .545 .980],'OnViolet',[.090 .090 .106], ...
    'Observed',[.50 .70 .94],'Model',[.95 .72 .40],'Lambda',[.44 .82 .71], ...
    'Premium',[.94 .55 .49],'Reference',[.78 .78 .83]);
if nargin==0, return; end
fig.Color=theme.Canvas;
if isprop(fig,'Theme'), fig.Theme='dark'; end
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
    elseif isa(item,'matlab.ui.container.Tab')
        % MATLAB draws the tab buttons itself; only their titles can take a colour.
        item.BackgroundColor=theme.Surface; item.ForegroundColor=theme.Violet;
    elseif isa(item,'matlab.ui.container.Panel')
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
                item.BackgroundColor=theme.Action; item.FontColor=theme.OnViolet; item.FontWeight='bold';
            case 'vasicek-heading'
                item.FontColor=theme.Violet;
            case {'vasicek-formula','vasicek-value'}
                item.FontColor=theme.Text;
            case 'vasicek-metric'
                item.FontColor=theme.Model; item.FontWeight='bold';
        end
    end
end
end
