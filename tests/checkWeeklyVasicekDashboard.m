function checkWeeklyVasicekDashboard
% Check the dashboard's calculations and real controls, not just that it opens.
root=fileparts(fileparts(mfilename('fullpath')));
modelDir=fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir); pathCleanup=onCleanup(@() rmpath(modelDir));
settings=struct('StartDate',datetime(2001,7,31),'EndDate',datetime(2026,11,6), ...
    'Sampling','Friday values','Objective','Price errors','Maturities',1:10);
m=fitWeeklyVasicekDashboard(fullfile(root,'data','raw'),settings);
baselineFile=fullfile(root,'results','generated','vasicek-weekly-pricing','pricing_parameters.csv');
if ~isfile(baselineFile)
    % A fresh clone has no generated CSVs. Run the old script for the comparison.
    evalin('base',['run(''',strrep(fullfile(modelDir,'WeeklyBondPricing.m'),'''',''''''),''');']);
    close all;
end
baseline=readtable(baselineFile);
assert(abs(m.theta-baseline.theta)<1e-10 && abs(m.rbar-baseline.rbar)<1e-10);
assert(abs(m.sigma-baseline.sigma)<1e-12 && abs(m.lambda-baseline.lambda)<1e-7);
assert(all(weekday(m.Dates)==6) && all(days(diff(m.Dates))==7));
assert(all(abs(exp(-m.ModelYields.*m.Maturities)-m.ModelPrices)<1e-12,'all'));

ui=WeeklyVasicekDashboard;
figCleanup=onCleanup(@() delete(ui.Figure));
assert(~isempty(ui.Figure.UserData),'Dashboard did not fit on launch.');
assert(~contains(ui.Status.Text,'Fit not updated'),ui.Status.Text);
y=ui.Figure.UserData;
assert(strcmp(y.Settings.Objective,'Yield errors'));
assert(y.YieldRMSE<=m.YieldRMSE+1e-8,'Yield fitting should minimize yield RMSE.');
ui.HistoryChoice.Value='2Y'; feval(ui.HistoryChoice.ValueChangedFcn,ui.HistoryChoice,[]);
ui.Save([],[]);
out=fullfile(root,'results','generated','vasicek-dashboard');
assert(isfile(fullfile(out,'estimation.png')) && isfile(fullfile(out,'pricing.png')));

% Refit the real app with a shorter window, weekly averages, and fewer maturities.
ui.From.Value=datetime(2005,1,1); ui.To.Value=datetime(2024,12,31);
ui.Sampling.Value='Weekly averages'; ui.Maturities.Value={'2Y','5Y','10Y'};
feval(ui.Sampling.ValueChangedFcn,ui.Sampling,[]);
assert(contains(ui.Status.Text,'Inputs changed'));
ui.Refit([],[]); z=ui.Figure.UserData;
assert(isequal(z.Maturities,[2 5 10]));
assert(z.Dates(1)>=ui.From.Value && z.Dates(end)<=ui.To.Value);
assert(strcmp(z.Settings.Sampling,'Weekly averages'));
assert(abs(z.theta-y.theta)>1e-8);

% A bad date range must show an error, not overwrite the last valid fit.
ui.From.Value=datetime(2026,1,1); ui.To.Value=datetime(2025,1,1);
ui.Refit([],[]); assert(contains(ui.Status.Text,'Fit not updated'));
assert(isequal(ui.Figure.UserData,z));
fprintf('PASS: dashboard baseline, yield fit, controls, refit, exports, and invalid inputs\n');
end
