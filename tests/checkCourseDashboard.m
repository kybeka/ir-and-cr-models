function checkCourseDashboard
% Compare the embedded PCA with the original calculation, then check isolation.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'atelier'));
addpath(fullfile(root,'atelier','02-principal-component-analysis'),fullfile(root,'atelier','03-vasicek-model'));
dataDir=fullfile(root,'data','raw'); scratch=tempname; mkdir(scratch);
removeScratch=onCleanup(@() rmdir(scratch,'s'));
script=fullfile(root,'atelier','02-principal-component-analysis','YieldCurvePCA.m');
original=fileread(script);
% Keep the original calculation and CSV helpers; omit clearing and plotting.
plotStart=strfind(original,'%% 7. Plot'); helperStart=strfind(original,'%% Helper functions');
original=[original(1:plotStart(1)-1),original(helperStart(1):end)];
original=strrep(original,'clear; clc; close all;','');
original=strrep(original,"outputDir = fullfile(projectDir, 'results', 'generated', 'pca');", ...
    "outputDir = '"+replace(string(scratch),"'","''")+"';");
for source={'GSW','FRED'}
    for changes=[false true]
        code=strrep(original,"dataSource = 'GSW'","dataSource = '"+source{1}+"'");
        if changes, code=strrep(code,'useChanges = false','useChanges = true'); end
        temporary=[tempname(fileparts(script)),'.m']; removeTemporary=onCleanup(@() delete(temporary));
        fid=fopen(temporary,'w'); assert(fid>=0); fprintf(fid,'%s',code); fclose(fid);
        reference=[]; evalc('reference=runReference(temporary);');
        settings=struct('Source',source{1},'StartDate',datetime(1982,1,1),'EndDate',datetime(2026,11,1), ...
            'UseChanges',changes,'MaxMaturity',10,'Components',3);
        model=fitYieldCurvePCA(dataDir,settings);
        assert(isequal(model.Dates,reference.Dates) && isequal(model.Input,reference.Input));
        assert(max(abs(model.Loadings-reference.Loadings),[],'all')<1e-10);
        assert(max(abs(model.Scores-reference.Scores),[],'all')<1e-9);
        assert(max(abs(model.RMSE_bp-100*reference.RMSE_pp))<1e-10);
        fprintf('PASS: PCA matches original script | %s | changes=%d\n',source{1},changes);
        clear removeTemporary;
    end
end
sentinel=uifigure('Visible','off'); closeSentinel=onCleanup(@() delete(sentinel));
warningId='MATLAB:handle_graphics:exceptions:SceneNode';
beforeWarning=warning('query',warningId);
ui=CourseDashboard(dataDir,fullfile(scratch,'runs')); closeCourse=onCleanup(@() delete(ui.Figure));
assert(isequal(warning('query',warningId),beforeWarning),'Startup changed the MATLAB warning settings.');
useOriginalModelSetup(ui);
assert(isvalid(sentinel),'The course launcher closed another window.');
assert(isequal({ui.Tabs.Children.Title},{'Yield curve','PCA','Vasicek','N-Factor'}));
assert(isequal({ui.Vasicek.Tabs.Children.Title},{'Estimation','Pricing','Term premium','Calculations','Saved runs'}));
assert(ui.Vasicek.Tabs.SelectedTab==ui.Vasicek.EstimationTab);
assert(ui.Vasicek.Figure==ui.Figure && ui.Vasicek.ModelHost==ui.VasicekTab);
assert(isempty(ui.NFactorTab.UserData));
assert(isequal({ui.NFactor.Tabs.Children.Title},{'Estimation','Pricing','Term premium','Volatility'}));
assert(isempty(ui.NFactor.VolatilityAxes.Children) && isempty(ui.NFactor.VolatilityTab.UserData));
beforeVasicek=ui.Vasicek.ModelHost.UserData; assert(beforeVasicek.PricingComplete,ui.Vasicek.Status.Text);
ui.PCA.Source.Value='FRED'; feval(ui.PCA.Source.ValueChangedFcn,ui.PCA.Source,[]);
ui.PCA.Mode.Value=1; ui.PCA.Run([],[]);
pca=ui.PCA.ModelHost.UserData;
assert(strcmp(pca.Settings.Source,'FRED') && pca.Settings.UseChanges);
assert(isequaln(beforeVasicek,ui.Vasicek.ModelHost.UserData));
ui.Vasicek.RollingLambda.Value=true; ui.Vasicek.WindowWeeks.Value=10;
feval(ui.Vasicek.RollingLambda.ValueChangedFcn,ui.Vasicek.RollingLambda,[]);
ui.Vasicek.FitPricing([],[]); vasicek=ui.Vasicek.ModelHost.UserData;
assert(vasicek.PricingComplete && vasicek.PricingDates(1)==vasicek.CalibrationDates(10));
assert(isequaln(pca,ui.PCA.ModelHost.UserData));
ui.Tabs.SelectedTab=ui.NFactorTab;
ui.PCA.Save([],[]); assert(~contains(ui.PCA.Status.Text,'Save did not finish'),ui.PCA.Status.Text);
assert(ui.Tabs.SelectedTab==ui.NFactorTab);
folder=getappdata(ui.PCATab,'LastSavedRun'); assert(isfile(fullfile(folder,'pca.png')));
fit=readtable(fullfile(folder,'pca_fit.csv')); assert(max(abs(fit.RMSE_bp-pca.RMSE_bp'))<1e-10);
ui.Vasicek.Save([],[]); assert(~contains(ui.Vasicek.Status.Text,'Save did not finish'),ui.Vasicek.Status.Text);
assert(ui.Tabs.SelectedTab==ui.NFactorTab);
folder=getappdata(ui.VasicekTab,'LastSavedRun'); assert(isfile(fullfile(folder,'pricing.png')));
clear closeCourse;
standalone=WeeklyVasicekDashboard(dataDir,fullfile(scratch,'standalone'));
closeStandalone=onCleanup(@() delete(standalone.Figure));
useOriginalModelSetup(standalone);
assert(standalone.ModelHost==standalone.Figure && standalone.Figure.UserData.PricingComplete);
assert(standalone.Tabs.SelectedTab==standalone.CalculationTab);
assert(abs(standalone.Figure.UserData.rbar-beforeVasicek.rbar)<1e-12);
fprintf('PASS: three workspace topics, restored warnings, independent state, ten-week pricing, saved exports and standalone launcher\n');
end

function reference=runReference(script)
rmse=[]; % Declare the script variable so MATLAB does not call its rmse function.
run(script);
reference=struct('Dates',dates,'Input',Y,'Loadings',A,'Scores',Z,'RMSE_pp',rmse);
end
