function checkWeeklyVasicekForecasts
% Check the time boundary explicitly, including unstable fits and data gaps.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'atelier'));
modelDir=fullfile(root,'atelier','03-vasicek-model'); addpath(modelDir);
random=rng; restoreRandom=onCleanup(@() rng(random)); rng(7);
dates=datetime(2020,1,3)+calweeks((0:59)'); rates=zeros(60,1); rates(1)=.03;
for k=2:60, rates(k)=.001+.95*rates(k-1)+.001*randn; end
f=rollingWeeklyVasicekRates(dates,rates,10,4); t=f.Series;
assert(f.ScoredWeeks==50 && f.FittedWindows==51 && all(isnan(t.Forecast_decimal(1:9))));
origin=30; x=rates(21:29); y=rates(22:30);
b=sum((x-mean(x)).*(y-mean(y)))/sum((x-mean(x)).^2); a=mean(y)-b*mean(x);
sigma=sqrt(sum((y-a-b*x).^2)/7);
assert(abs(t.Intercept(origin)-a)<1e-12 && abs(t.Persistence(origin)-b)<1e-12);
assert(t.TrainingStart(origin)==dates(21) && t.OriginWeek(origin)==dates(30) && t.TargetWeek(origin)==dates(31));
assert(t.TrainingPairs(origin)==9 && abs(t.Sigma_weekly(origin)-sigma)<1e-12);
assert(abs(t.Forecast_decimal(origin)-(a+b*rates(30)))<1e-12);
assert(abs(t.Theta_weekly(origin)-(1-b))<1e-12);
if b>0 && b<1, assert(abs(t.Rbar_decimal(origin)-a/(1-b))<1e-12); end
assert(abs(t.Error_bp(origin)-1e4*(rates(31)-a-b*rates(30)))<1e-10);
assert(t.Status(end)=="No target observation" && isnan(t.Actual_decimal(end)));
assert(t.TargetWeek(end)==dates(end)+calweeks(1) && isfinite(t.Forecast_decimal(end)));
altered=rates; altered(31:end)=altered(31:end)+.03;
future=rollingWeeklyVasicekRates(dates,altered,10,4);
columns={'Intercept','Persistence','Theta_weekly','Rbar_decimal','Sigma_weekly','Forecast_decimal'};
assert(isequaln(t(1:30,columns),future.Series(1:30,columns)), ...
    'Changing the target or later data changed a forecast made earlier.');
assert(abs(t.Error_bp(30)-future.Series.Error_bp(30))>1);
scored=isfinite(t.Error_bp);
assert(abs(f.RMSE_bp-sqrt(mean(t.Error_bp(scored).^2)))<1e-12);
assert(abs(f.LastRateRMSE_bp-1e4*sqrt(mean((t.Actual_decimal(scored)-rates(scored)).^2)))<1e-12);
assert(abs(f.RMSEHistory.ModelRMSE_bp(13)-sqrt(mean(t.Error_bp(10:13).^2)))<1e-12);
assert(f.RMSEHistory.ErrorWindowStart(13)==dates(11));
perfect=zeros(25,1); perfect(1)=.08;
for k=2:25, perfect(k)=.002+.9*perfect(k-1); end
known=rollingWeeklyVasicekRates(dates(1:25),perfect,10,4);
valid=isfinite(known.Series.Forecast_decimal);
assert(max(abs(known.Series.Rbar_decimal(valid)-.02))<1e-10);
assert(max(abs(known.Series.Theta_weekly(valid)-.1))<1e-10);
assert(max(known.Series.Sigma_weekly(valid))<1e-12 && known.RMSE_bp<1e-9);
explosive=.02*1.02.^(0:24)'; unstable=rollingWeeklyVasicekRates(dates(1:25),explosive,10,4);
assert(unstable.ScoredWeeks==15 && unstable.UnstableWindows==16);
assert(all(isnan(unstable.Series.Rbar_decimal)) && unstable.RMSE_bp<1e-8);
flat=rollingWeeklyVasicekRates(dates(1:25),.02*ones(25,1),10,4);
assert(flat.ScoredWeeks==0 && isnan(flat.RMSE_bp));
keep=[1:19 21:45]; gap=rollingWeeklyVasicekRates(dates(keep),rates(keep),10,4);
assert(isfinite(gap.Series.Forecast_decimal(19)) && isnan(gap.Series.Error_bp(19)));
assert(all(gap.Series.Status(20:28)=="Gap in training window"));
assert(isfinite(gap.Series.Forecast_decimal(29)) && gap.Series.OriginWeek(29)==dates(30));
assert(all(isnan(gap.RMSEHistory.ModelRMSE_bp(29:31))) && isfinite(gap.RMSEHistory.ModelRMSE_bp(32)));
long=rollingWeeklyVasicekRates(dates,rates,100,4); assert(long.ScoredWeeks==0);
fprintf('PASS: past-only forecasts, direct regression, units, sigma, unstable fits, baseline, gaps and long windows\n');

out=tempname; mkdir(out); remove=onCleanup(@() rmdir(out,'s'));
ui=CourseDashboard(fullfile(root,'data','raw'),out); closeUI=onCleanup(@() delete(ui.Figure)); v=ui.Vasicek;
useOriginalModelSetup(ui);
before=v.ModelHost.UserData;
v.Forecast.TrainingWeeks.Value=10; feval(v.Forecast.TrainingWeeks.ValueChangedFcn,v.Forecast.TrainingWeeks,[]);
after=v.ModelHost.UserData;
assert(after.RateForecast.TrainingWeeks==10 && after.RateForecast.ScoredWeeks==numel(after.Rates)-10);
assert(after.rbar==before.rbar && after.theta==before.theta && after.sigma==before.sigma);
assert(after.lambda==before.lambda && isequal(after.ModelYields,before.ModelYields) && after.PricingComplete);
v.Forecast.ErrorWeeks.Value=10; feval(v.Forecast.ErrorWeeks.ValueChangedFcn,v.Forecast.ErrorWeeks,[]);
after=v.ModelHost.UserData; assert(after.RateForecast.ErrorWeeks==10);
assert(contains(v.Forecast.Summary.Text,'Past-only') && contains(v.Forecast.Summary.Text,'last-rate rule'));
plotted=findobj(v.Forecast.ThetaAxes,'Type','line');
assert(any(arrayfun(@(line) isequaln(line.YData(:),100*after.RateForecast.Series.Theta_weekly),plotted)));
ui.Tabs.SelectedTab=ui.VasicekTab; v.Tabs.SelectedTab=v.EstimationTab; v.EstimationViews.SelectedTab=v.ForecastTab;
v.Save([],[]); assert(~contains(v.Status.Text,'Save did not finish'),v.Status.Text);
assert(v.EstimationViews.SelectedTab==v.ForecastTab);
saved=getappdata(v.ModelHost,'LastSavedRun');
csv=readtable(fullfile(saved,'rolling_rate_forecasts.csv'));
assert(max(abs(csv.Forecast_decimal-after.RateForecast.Series.Forecast_decimal),[],'omitnan')<1e-12);
assert(isfile(fullfile(saved,'rate_forecast_rmse.csv')) && isfile(fullfile(saved,'rolling-rate-forecasts.png')));
runs=readWeeklyVasicekRuns(fullfile(out,'vasicek-dashboard','runs'));
assert(runs.RateTrainingWeeks==10 && runs.ForecastWeeks==after.RateForecast.ScoredWeeks);
assert(abs(runs.ForecastRMSE_bp-after.RateForecast.RMSE_bp)<1e-10);
assert(abs(runs.LastRateForecastRMSE_bp-after.RateForecast.LastRateRMSE_bp)<1e-10);
old=readtable(fullfile(saved,'summary.csv'));
old(:,{'RateTrainingWeeks','ForecastRMSEWindowWeeks','ForecastWeeks','ForecastRMSE_bp','LastRateForecastRMSE_bp','UnstableRateWindows'})=[];
folder=fullfile(out,'vasicek-dashboard','runs','legacy'); mkdir(folder); writetable(old,fullfile(folder,'summary.csv'));
runs=readWeeklyVasicekRuns(fullfile(out,'vasicek-dashboard','runs'));
assert(height(runs)==2 && sum(isnan(runs.ForecastRMSE_bp))==1);
v.Forecast.TrainingWeeks.Value=5200; feval(v.Forecast.TrainingWeeks.ValueChangedFcn,v.Forecast.TrainingWeeks,[]);
assert(contains(v.Forecast.Summary.Text,'No scored forecasts') && v.ModelHost.UserData.PricingComplete);
v.From.Value=datetime(2005,1,7); feval(v.From.ValueChangedFcn,v.From,[]);
assert(contains(v.Forecast.Summary.Text,'Inputs changed') && isempty(v.Forecast.ThetaAxes.Children));
fprintf('PASS: embedded rolling controls, separate pricing state, plots, saved forecasts, older runs and stale inputs\n');
end
