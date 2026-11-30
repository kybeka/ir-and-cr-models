% Step 3: split each fitted yield into an expected-rate part and a term premium.
% Both definitions in section 2.2.2 are kept, so their difference is visible.
run(fullfile(fileparts(mfilename('fullpath')),'WeeklyBondPricing.m'));
close all;
outputDir = fullfile(projectDir,'results','generated','vasicek-weekly-term-premium');
if ~isfolder(outputDir), mkdir(outputDir); end
parts = weeklyVasicekDecomposition(rPricing,theta,rbar,sigma,lambda,Delta,nWeeks);

% All rates above are annualized decimals. Multiply by 100 for percent and
% by 10,000 for basis points in the saved summary and charts.
Summary = table(tau',nWeeks',100*mean(parts.modelYield,1)', ...
    100*mean(parts.exactRate,1)',1e4*mean(parts.exactPremium,1)', ...
    100*mean(parts.averageRate,1)',1e4*mean(parts.approxPremium,1)', ...
    1e4*mean(parts.convexity,1)', ...
    'VariableNames',{'Years','Weeks','ModelYield_pct','ExactRate_pct', ...
    'ExactPremium_bp','AverageExpectedRate_pct','ApproxPremium_bp','Convexity_bp'});
Latest = table(tau',100*parts.modelYield(end,:)',100*parts.exactRate(end,:)', ...
    1e4*parts.exactPremium(end,:)',100*parts.averageRate(end,:)', ...
    1e4*parts.approxPremium(end,:)',1e4*(yData(end,:)-parts.modelYield(end,:))', ...
    'VariableNames',{'Years','ModelYield_pct','ExactRate_pct','ExactPremium_bp', ...
    'AverageExpectedRate_pct','ApproxPremium_bp','GSWMinusModel_bp'});

% Keep the fit error separate. Reference yield = exact rate + exact premium
% + (GSW yield - model yield). Calling that whole gap a premium would hide misfit.
[weekGrid,maturityGrid] = ndgrid(1:numel(pricingDates),1:numel(tau));
History = table(pricingDates(weekGrid(:)),sourceDates(weekGrid(:)), ...
    reshape(tau(maturityGrid),[],1),parts.modelYield(:),parts.exactRate(:), ...
    parts.exactPremium(:),parts.averageRate(:),parts.approxPremium(:), ...
    parts.convexity(:),yData(:)-parts.modelYield(:), ...
    'VariableNames',{'Week','SourceDate','Years','ModelYield','ExactRate', ...
    'ExactPremium','AverageExpectedRate','ApproxPremium','Convexity','GSWMinusModel'});
writetable(Summary,fullfile(outputDir,'term_premium_summary.csv'));
writetable(Latest,fullfile(outputDir,'latest_decomposition.csv'));
writetable(History,fullfile(outputDir,'term_premium_history.csv'));
fprintf('\nSTEP 3: term premiums, section 2.2.2\n');
disp(Summary);
fprintf('Exact rate + exact premium = model yield, not necessarily the GSW yield.\n');
fprintf('With fixed parameters and constant lambda, both premium versions are constant over time at each maturity.\n');

figure('Name','Weekly Vasicek: term premiums','Color',[0.12 0.12 0.12]);
tiledlayout(2,2);
nexttile;
plot(tau,100*mean(parts.modelYield,1),'o-',tau,100*mean(parts.exactRate,1),'s--', ...
    tau,100*mean(parts.averageRate,1),'d:'); grid on;
xlabel('Years to maturity'); ylabel('Annual rate (%)'); title('Average yield and rate components');
legend('Model yield','Exact rate component','Average expected rate','Location','best');
nexttile;
plot(tau,1e4*mean(parts.exactPremium,1),'o-',tau,1e4*mean(parts.approxPremium,1),'s--'); grid on;
xlabel('Years to maturity'); ylabel('Premium (basis points)'); title('Two definitions of the premium');
legend('Exact','Approximate','Location','best');
nexttile;
plot(pricingDates,100*parts.modelYield(:,end),pricingDates,100*parts.exactRate(:,end),'--'); grid on;
xlabel('Week'); ylabel('Annual rate (%)'); title('10-year model yield and exact rate component');
legend('Model yield','Exact rate component','Location','best');
nexttile;
plot(tau,1e4*mean(parts.convexity,1),'o-'); grid on;
xlabel('Years to maturity'); ylabel('Difference (basis points)'); title('Average expected rate minus exact component');
exportgraphics(gcf,fullfile(outputDir,'term_premiums.png'),'Resolution',120, ...
    'BackgroundColor',[0.12 0.12 0.12]);
