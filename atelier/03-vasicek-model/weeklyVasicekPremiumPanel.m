function ui = weeklyVasicekPremiumPanel(parent,showCalculation,theme)
% The third project stage: explain and inspect the split of the current fit.
if nargin<3, theme=weeklyVasicekTheme; end
layout=uigridlayout(parent,[2 3]); layout.ColumnWidth={350,'1x','1x'}; layout.RowHeight={'1x','1x'};
left=uigridlayout(layout,[6 1]); left.Layout.Row=[1 2]; left.RowHeight={52,76,32,32,195,'1x'};
definitionGrid=uigridlayout(left,[2 1]); definitionGrid.Padding=[0 0 0 0]; definitionGrid.RowHeight={18,28}; definitionGrid.RowSpacing=4;
uilabel(definitionGrid,'Text','Premium definition');
definition=uidropdown(definitionGrid,'Items',{'Exact (handout)','Yield minus average expected rate'},'ValueChangedFcn',@draw);
viewGrid=uigridlayout(left,[2 2]); viewGrid.Padding=[0 0 0 0]; viewGrid.RowHeight={28,28}; viewGrid.RowSpacing=6; viewGrid.ColumnWidth={75,'1x'};
uilabel(viewGrid,'Text','View'); view=uidropdown(viewGrid,'Items',{'One week','Sample average'},'ValueChangedFcn',@draw);
uilabel(viewGrid,'Text','Week'); week=uidropdown(viewGrid,'Items',{'Fit pricing first'},'ValueChangedFcn',@draw);
maturityGrid=uigridlayout(left,[1 2]); maturityGrid.Padding=[0 0 0 0]; maturityGrid.ColumnWidth={110,'1x'};
uilabel(maturityGrid,'Text','Bond maturity'); maturity=uidropdown(maturityGrid,'Items',{'10Y'},'ValueChangedFcn',@draw);
explainButton=uibutton(left,'Text','Show this week''s calculation','Tag','vasicek-primary','ButtonPushedFcn',@explain);
values=uitable(left,'ColumnEditable',false,'RowName',{},'ColumnName',{'Component','Value','Unit'}, ...
    'ColumnWidth',{190,75,55});
note=uilabel(left,'WordWrap','on','VerticalAlignment','top','FontSize',12);
rateAx=uiaxes(layout); rateAx.Layout.Row=1; rateAx.Layout.Column=2;
premiumAx=uiaxes(layout); premiumAx.Layout.Row=1; premiumAx.Layout.Column=3;
historyAx=uiaxes(layout); historyAx.Layout.Row=2; historyAx.Layout.Column=2;
bridgeAx=uiaxes(layout); bridgeAx.Layout.Row=2; bridgeAx.Layout.Column=3;
model=[];
ui=struct('Update',@update,'Clear',@clearResults,'Definition',definition,'View',view,'Week',week, ...
    'Maturity',maturity,'Values',values,'Note',note,'RateAxes',rateAx,'PremiumAxes',premiumAx, ...
    'HistoryAxes',historyAx,'BridgeAxes',bridgeAx,'Explain',@explain,'Selection',@selection);
clearResults('Fit pricing first. The term premium is then calculated from that same fit.');

    function clearResults(message)
        model=[]; parent.UserData=[]; values.Data={}; note.Text=message;
        controls={definition,view,week,maturity,explainButton};
        for k=1:numel(controls), controls{k}.Enable='off'; end
        for ax={rateAx,premiumAx,historyAx,bridgeAx}
            cla(ax{1}); title(ax{1},'Fit pricing to extract the premium');
        end
        weeklyVasicekTheme(ancestor(parent,'figure'));
    end

    function update(candidate)
        model=candidate;
        previous=maturity.Value; maturity.Items=cellstr(compose('%gY',model.Maturities));
        if ismember(previous,maturity.Items), maturity.Value=previous; else, maturity.Value=maturity.Items{end}; end
        week.Items=cellstr(string(model.PricingDates,'yyyy-MM-dd')); week.Value=week.Items{end};
        controls={definition,view,week,maturity,explainButton};
        for k=1:numel(controls), controls{k}.Enable='on'; end
        draw([],[]);
    end

    function chosen=selection
        chosen=struct('Definition',definition.Value,'View',view.Value,'Week',week.Value,'Maturity',maturity.Value);
    end

    function draw(~,~)
        if isempty(model), return; end
        p=model.TermPremium; exact=strcmp(definition.Value,'Exact (handout)');
        j=find(model.Maturities==sscanf(maturity.Value,'%f'),1);
        if strcmp(view.Value,'Sample average')
            week.Enable='off'; explainButton.Enable='off'; row=[]; heading='Average over priced weeks';
        else
            week.Enable='on'; explainButton.Enable='on'; row=find(strcmp(week.Items,week.Value),1);
            heading=['Week ',week.Value];
        end
        if exact
            rate=p.exactRate; premium=p.exactPremium; rateName='Exact rate part'; premiumName='Exact premium';
        else
            rate=p.averageRate; premium=p.approxPremium; rateName='Average expected rate'; premiumName='Approx. premium';
        end
        if isempty(row)
            selectedRate=mean(rate,1); selectedPremium=mean(premium,1);
            modelYield=mean(p.modelYield,1); expected=mean(p.averageRate,1);
            exactRate=mean(p.exactRate,1); exactPremium=mean(p.exactPremium,1); approxPremium=mean(p.approxPremium,1);
            gap=mean(p.referenceGap,1); reference=mean(p.referenceYield,1); convexity=mean(p.convexity,1);
        else
            selectedRate=rate(row,:); selectedPremium=premium(row,:); modelYield=p.modelYield(row,:);
            expected=p.averageRate(row,:); exactRate=p.exactRate(row,:);
            exactPremium=p.exactPremium(row,:); approxPremium=p.approxPremium(row,:);
            gap=p.referenceGap(row,:); reference=p.referenceYield(row,:); convexity=p.convexity(row,:);
        end
        values.Data={'Observed yield',sprintf('%.3f',100*reference(j)),'%'; ...
            'Model yield',sprintf('%.3f',100*modelYield(j)),'%'; ...
            rateName,sprintf('%.3f',100*selectedRate(j)),'%'; ...
            premiumName,sprintf('%.2f',1e4*selectedPremium(j)),'bp'; ...
            'Convexity gap',sprintf('%.2f',1e4*convexity(j)),'bp'; ...
            'Fit gap: data - model',sprintf('%+.2f',1e4*gap(j)),'bp'};
        if model.Settings.RollingLambda
            behavior=sprintf('Rolling lambda: %d-week windows. The premium changes with the applied lambda.',model.Settings.WindowWeeks);
        else
            behavior='Single lambda: a flat premium over time is a restriction of this model.';
        end
        note.Text=sprintf(['%s | %s\n%s\n\n', ...
            'Exact rate: keep random rate moves, set lambda to zero.\n', ...
            'Average rate: mean expected future short rates. Their gap is convexity.\n\n', ...
            'The split explains the model yield. The data fit gap stays separate.'],heading,maturity.Value,behavior);
        cla(rateAx); plot(rateAx,model.Maturities,100*modelYield,'o-','Color',theme.Model,'LineWidth',1.8); hold(rateAx,'on');
        plot(rateAx,model.Maturities,100*exactRate,'s--','Color',theme.Observed,'LineWidth',1.5);
        plot(rateAx,model.Maturities,100*expected,'d:','Color',theme.Lambda,'LineWidth',1.5); hold(rateAx,'off'); grid(rateAx,'on');
        title(rateAx,{heading,'Model yield and the two rate components'}); xlabel(rateAx,'Years to maturity'); ylabel(rateAx,'Annual rate (%)');
        legend(rateAx,'Model yield','Exact rate part','Average expected rate','Location','best');
        cla(premiumAx); hold(premiumAx,'on');
        firstWidth=1; secondWidth=1; if exact, firstWidth=2; else, secondWidth=2; end
        plot(premiumAx,model.Maturities,1e4*exactPremium,'o-','Color',theme.Premium,'LineWidth',firstWidth);
        plot(premiumAx,model.Maturities,1e4*approxPremium,'s--','Color',theme.Lambda,'LineWidth',secondWidth);
        yline(premiumAx,0,':','Color',theme.Reference); hold(premiumAx,'off'); grid(premiumAx,'on');
        title(premiumAx,'Term premium by maturity'); xlabel(premiumAx,'Years to maturity'); ylabel(premiumAx,'Premium (bp)');
        legend(premiumAx,'Exact','Yield minus average expected rate','Location','best');
        dates=(model.PricingDates(1):calweeks(1):model.PricingDates(end))';
        [~,rows]=ismember(model.PricingDates,dates); history=nan(numel(dates),2);
        history(rows,:)=[1e4*p.exactPremium(:,j),1e4*p.approxPremium(:,j)];
        cla(historyAx); plot(historyAx,dates,history(:,1),'Color',theme.Premium,'LineWidth',1.6); hold(historyAx,'on');
        plot(historyAx,dates,history(:,2),'--','Color',theme.Lambda,'LineWidth',1.5); hold(historyAx,'off'); grid(historyAx,'on');
        limits=[min(history,[],'all','omitnan'),max(history,[],'all','omitnan')]; padding=max(1,0.1*diff(limits));
        ylim(historyAx,limits+[-padding padding]);
        title(historyAx,[maturity.Value,' premium over time']); ylabel(historyAx,'Premium (bp)');
        legend(historyAx,'Exact','Yield minus average expected rate','Location','best');
        bridge=[selectedRate(j),selectedPremium(j),modelYield(j),gap(j),reference(j)];
        drawBridge(bridge);
        parent.UserData=struct('Selection',selection(),'Row',row,'Years',model.Maturities(j), ...
            'Rate',selectedRate(j),'Premium',selectedPremium(j),'ModelYield',modelYield(j), ...
            'ReferenceGap',gap(j),'ReferenceYield',reference(j), ...
            'IdentityError',selectedRate(j)+selectedPremium(j)+gap(j)-reference(j));
        weeklyVasicekTheme(ancestor(parent,'figure'));
    end

    function drawBridge(components)
        cla(bridgeAx); hold(bridgeAx,'on');
        components=100*components; starts=[0,components(1),0,components(3),0];
        ends=starts+components;
        colors=[theme.Lambda;theme.Premium;theme.Model;theme.Reference;theme.Observed];
        padding=max(0.03,0.05*(max([starts ends])-min([starts ends])));
        for k=1:5
            bottom=min(starts(k),ends(k)); top=max(starts(k),ends(k));
            patch(bridgeAx,k+[-.33 .33 .33 -.33],[bottom bottom top top],colors(k,:),'EdgeColor','none');
            text(bridgeAx,k,top+padding,sprintf('%.3f',components(k)), ...
                'HorizontalAlignment','center','FontSize',10,'Color',bridgeAx.XColor);
        end
        yline(bridgeAx,0,':','Color',theme.Reference); hold(bridgeAx,'off'); grid(bridgeAx,'on');
        bridgeAx.XTick=1:5; bridgeAx.XTickLabel={'Rate part','+ premium','Model','+ fit gap','Observed'};
        xlim(bridgeAx,[.4 5.6]); ylim(bridgeAx,[min([starts ends])-padding,max([starts ends])+3*padding]);
        title(bridgeAx,'Rate + premium + fit gap = observed yield'); ylabel(bridgeAx,'Annual rate (%)');
    end

    function explain(~,~)
        if isempty(model) || ~strcmp(view.Value,'One week'), return; end
        showCalculation(week.Value,maturity.Value);
    end
end
