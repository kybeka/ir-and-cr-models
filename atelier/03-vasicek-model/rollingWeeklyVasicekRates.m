function result = rollingWeeklyVasicekRates(weeks,rates,trainingWeeks,errorWeeks,options)
% Fit through each Friday and predict the next one. Expanding fits keep the first date.
if nargin<5, options=struct(); end
if ~isfield(options,'RateWindowMode'), options.RateWindowMode='Rolling'; end
mode=validatestring(options.RateWindowMode,{'Rolling','Expanding'});
expanding=strcmp(mode,'Expanding');
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))),'common'));
validateattributes(trainingWeeks,{'numeric'},{'scalar','finite','integer','>=',10});
validateattributes(errorWeeks,{'numeric'},{'scalar','finite','integer','>=',2});
weeks=weeks(:); rates=rates(:); n=numel(rates);
assert(n==numel(weeks) && n>0 && all(isfinite(rates)),'Each week needs a finite short rate.');
assert(all(days(diff(weeks))>0) && all(mod(days(diff(weeks)),7)==0), ...
    'Rate weeks must be distinct, increasing weekly labels.');
target=weeks+calweeks(1); actual=nan(n,1);
[present,location]=ismember(target,weeks); actual(present)=rates(location(present));
start=NaT(n,1); pairs=zeros(n,1); a=nan(n,1); b=a; theta=a; rbar=a; sigma=a; forecast=a;
stable=false(n,1); capped=stable; rawB=b; status=repmat("Warm-up",n,1);
consecutive=days(diff(weeks))==7;
for origin=trainingWeeks:n
    first=origin-trainingWeeks+1;
    if expanding, first=1; end
    rows=first:origin;
    pair=rows(1:end-1);
    % As in the main sample, an expanding fit skips pairs across a gap.
    % A rolling fit requires the entire specified calendar window.
    if ~expanding && ~all(consecutive(pair))
        status(origin)="Gap in training window"; continue;
    end
    pair=pair(consecutive(pair));
    if numel(pair)<trainingWeeks-1, continue; end
    x=rates(pair); y=rates(pair+1); design=[ones(size(x)),x];
    if rank(design)<2
        status(origin)="No variation in training rates"; continue;
    end
    % The target observation is used only for scoring, never for this fit.
    fitted=estimateRateAR1(x,y,mean(rates(rows)),options);
    start(origin)=weeks(rows(1)); pairs(origin)=numel(x);
    a(origin)=fitted.a; b(origin)=fitted.b; theta(origin)=fitted.theta;
    rawB(origin)=fitted.RawPersistence; capped(origin)=fitted.WasCapped;
    sigma(origin)=fitted.sigma;
    forecast(origin)=a(origin)+b(origin)*rates(origin);
    stable(origin)=b(origin)>0 && b(origin)<1;
    % Keep unstable AR(1) forecasts in the error score; do not force a rbar.
    if stable(origin), rbar(origin)=a(origin)/theta(origin); end
    status(origin)="Scored";
    if ~present(origin), status(origin)="No target observation"; end
end
scored=isfinite(forecast) & isfinite(actual); error=1e4*(actual-forecast);
baselineError=nan(n,1); baselineError(scored)=1e4*(actual(scored)-rates(scored));
series=table(start,weeks,target,pairs,a,b,theta,rbar,sigma,stable,forecast,actual,error,rates,baselineError,status, ...
    'VariableNames',{'TrainingStart','OriginWeek','TargetWeek','TrainingPairs','Intercept','Persistence', ...
    'Theta_weekly','Rbar_decimal','Sigma_weekly','StableMeanReversion','Forecast_decimal', ...
    'Actual_decimal','Error_bp','LastRateForecast_decimal','LastRateError_bp','Status'});
series.Theta_annual_approx=theta*52; series.Sigma_annual_approx=sigma*sqrt(52);
series.RawPersistence=rawB; series.WasCapped=capped;
h=weeklyVasicekRMSE(target(scored),error(scored)/1e4,errorWeeks);
baseline=weeklyVasicekRMSE(target(scored),baselineError(scored)/1e4,errorWeeks);
rmse=nan(n,1); lastRateRMSE=rmse; errorStart=NaT(n,1); counts=zeros(n,1);
rmse(scored)=h.RMSE_bp; lastRateRMSE(scored)=baseline.RMSE_bp;
errorStart(scored)=h.WindowStart; counts(scored)=h.ErrorsInWindow;
history=table(target,errorStart,counts,rmse,lastRateRMSE,'VariableNames', ...
    {'TargetWeek','ErrorWindowStart','ErrorsInWindow','ModelRMSE_bp','LastRateRMSE_bp'});
result=struct('Mode',mode,'TrainingWeeks',trainingWeeks,'ErrorWeeks',errorWeeks,'Series',series,'RMSEHistory',history, ...
    'ScoredWeeks',sum(scored),'FittedWindows',sum(isfinite(forecast)), ...
    'UnstableWindows',sum(isfinite(forecast) & ~stable), ...
    'RMSE_bp',sqrt(mean(error(scored).^2)),'LastRateRMSE_bp',sqrt(mean(baselineError(scored).^2)));
end
