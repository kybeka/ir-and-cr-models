function checkWeeklyVasicekSample
% A Friday start must not reduce the first weekly mean to a single day.
root=fileparts(fileparts(mfilename('fullpath'))); modelDir=fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir); cleanup=onCleanup(@() rmpath(modelDir));
settings=struct('StartDate',datetime(2001,7,31),'EndDate',datetime(2026,11,6), ...
    'Sampling','Weekly averages','Objective','Yield errors','Maturities',1:10);
averaged=estimateWeeklyVasicek(fullfile(root,'data','raw'),settings);
settings.StartDate=datetime(2001,8,3);
fridayStart=estimateWeeklyVasicek(fullfile(root,'data','raw'),settings);
assert(isequal(averaged.Dates,fridayStart.Dates));
assert(max(abs(averaged.Rates-fridayStart.Rates))<1e-15);
assert(abs(averaged.theta-fridayStart.theta)<1e-12 && abs(averaged.rbar-fridayStart.rbar)<1e-12);
assert(fridayStart.SourceStartDates(1)<settings.StartDate);
assert(numel(fridayStart.SourceRows{1})==4);
T=readtable(fullfile(root,'data','raw','DGS1MO.csv'),'TreatAsMissing',{'.','NA',''});
T.observation_date=datetime(T.observation_date);
firstWeek=T(T.observation_date>=datetime(2001,7,30) & T.observation_date<=datetime(2001,8,3),:);
assert(abs(fridayStart.Rates(1)-mean(firstWeek.DGS1MO,'omitnan')/100)<1e-15);
assert(abs(averaged.theta-0.0016638146792996578)<1e-10);
assert(abs(averaged.rbar-0.019065961788243602)<1e-10);
assert(abs(averaged.SampleMean-mean(averaged.Rates))<1e-15);
% These are distinct quantities in a finite-sample regression with an intercept.
identity=mean(averaged.CurrentRate)+(mean(averaged.NextRate)-mean(averaged.CurrentRate))/averaged.theta;
assert(abs(identity-averaged.rbar)<1e-12);
assert(abs(averaged.rbar-averaged.SampleMean)>0.001);
audit=fridayStart.SampleAudit;
assert(audit.Series=="DGS1MO" && audit.MaturityMonths==1 && audit.Delta_years==1/52);
assert(audit.FirstWeek==datetime(2001,8,3) && audit.LastWeek==datetime(2026,11,6));
assert(audit.RegressionPairs==numel(fridayStart.Residual));
assert(audit.FirstSourceDate==datetime(2001,7,31));
settings.Sampling='Friday values';
friday=estimateWeeklyVasicek(fullfile(root,'data','raw'),settings);
assert(abs(friday.rbar-0.0184570410621915)<1e-10 && abs(friday.theta-0.00250404480288335)<1e-10);
assert(all(cellfun(@numel,friday.SourceRows)==1));
% Independent FRED GUI export: includes Friday holidays using the earlier rate.
export=readtable(fullfile(root,'data','raw','DGS1MO_weekly_friday_eop.csv'));
export.observation_date=datetime(export.observation_date);
[found,index]=ismember(friday.Dates,export.observation_date);
assert(all(found) && max(abs(friday.Rates-export.DGS1MO(index)/100))<1e-15);
assert(sum(friday.SourceDates~=friday.Dates)==41);
assert(friday.SampleAudit.Aggregation=="End of Period");
assert(averaged.SampleAudit.Aggregation=="Average");
fprintf('PASS: 1-month source, weekly sample boundaries, full-week averages, sample-mean distinction and unchanged default fit\n');
end
