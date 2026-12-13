function checkCoursePresentationDashboard(previewDir)
% The presentation and detailed workspace share a window, not mutable results.
if nargin<1, previewDir=''; end
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
scratch=tempname; mkdir(scratch); cleanup=onCleanup(@() rmdir(scratch,'s'));
ui=CourseDashboard(fullfile(root,'data','raw'),scratch); closeUI=onCleanup(@() delete(ui.Figure));
assert(strcmp(ui.ViewChoice.Value,'Presentation') && strcmp(ui.PresentationHost.Visible,'on'));
assert(strcmp(ui.WorkspaceHost.Visible,'off') && ~isempty(ui.Presentation.HTML.HTMLSource));
drawnow;
assert(ui.PresentationHost.Position(3)>.9*ui.Figure.Position(3) && ...
    ui.PresentationHost.Position(4)>.75*ui.Figure.Position(4), ...
    'The presentation panel did not fill the course window.');
initialPosition=ui.Figure.Position;
ui.Figure.Position=[40 40 1280 720]; drawnow;
assert(ui.PresentationHost.Position(3)>1200 && ui.PresentationHost.Position(4)>600, ...
    'The presentation panel did not follow a projector-size window.');
ui.Figure.Position=initialPosition; drawnow;
report=ui.Presentation.Report(); assert(report.sample.pricingWeeks==1319 && numel(report.models)==3);
h=ui.Presentation.HTML; h.Data=struct('action','openSaved'); feval(h.DataChangedFcn,h,[]);
assert(contains(h.Data.notice,'No presentation runs'),'Opening an empty run collection should explain how to save first.');
beforePCA=ui.PCATab.UserData; beforeVasicek=ui.VasicekTab.UserData;
ui.Presentation.Apply(struct('RateEstimator','Anchored OLS','RiskSelection','All shocks','RollingLambda',true));
after=ui.Presentation.Report();
assert(after.settings.rolling && strcmp(after.settings.estimator,'Anchored OLS'));
assert(after.sample.pricingWeeks==1310 && numel(after.sample.sourceDates)==1310);
assert(isequaln(beforePCA,ui.PCATab.UserData) && isequaln(beforeVasicek,ui.VasicekTab.UserData));
assert(ui.Presentation.HTML.Data.report.rate.rbar==ui.Presentation.Comparison().Rate.rbar);
folder=ui.Presentation.Save();
assert(isfile(fullfile(folder,'index.html')) && isfile(fullfile(folder,'comparison.mat')));
saved=jsondecode(fileread(fullfile(folder,'presentation-data.json')));
assert(saved.settings.rolling && saved.models(3).yieldRMSE==after.models(3).yieldRMSE);
assert(strcmp(getappdata(ui.PresentationHost,'LastSavedRun'),folder));
ui.Presentation.Apply(struct());
assert(~ui.Presentation.Report().settings.rolling);
ui.Presentation.Open(folder);
assert(ui.Presentation.Report().settings.rolling && ...
    ui.Presentation.Report().models(3).yieldRMSE==after.models(3).yieldRMSE);
% Exercise the same action callback used by the HTML controls.
h=ui.Presentation.HTML;
h.Data=struct('action','workspace'); feval(h.DataChangedFcn,h,[]);
assert(strcmp(ui.ViewChoice.Value,'Full workspace') && strcmp(ui.WorkspaceHost.Visible,'on'));
ui.ShowPresentation(); assert(strcmp(ui.WorkspaceHost.Visible,'off'));
validBeforeBad=ui.Presentation.Report();
bad=struct('source','FRED daily','from','2026-11-06','to','2001-08-03', ...
    'estimator','Plain OLS','riskSelection','Level shock only','rolling',false,'windowWeeks',10);
h.Data=struct('action','run','settings',bad); feval(h.DataChangedFcn,h,[]);
assert(h.Data.error && isequaln(ui.Presentation.Report(),validBeforeBad),'A failed run replaced the valid results.');
ui.Presentation.Apply(struct());
if ~isempty(previewDir)
    if ~isfolder(previewDir), mkdir(previewDir); end
    h.Data=struct('report',ui.Presentation.Report(),'notice','','error',false);
    drawnow; pause(2); exportapp(ui.Figure,fullfile(previewDir,'matlab-presentation.png'));
    ui.ShowWorkspace(); ui.Tabs.SelectedTab=ui.VasicekTab;
    drawnow; exportapp(ui.Figure,fullfile(previewDir,'matlab-workspace.png'));
end
fprintf('PASS: MATLAB presentation view, independent workspace, HTML action bridge, settings, saved reports and failure preservation\n');
end
