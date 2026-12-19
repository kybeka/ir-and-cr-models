function ui = CourseDashboard(dataDir,outputDir)
% Start with a guided presentation; keep the detailed course workspace intact.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'atelier','01-yield-curves'));
addpath(fullfile(root,'atelier','02-principal-component-analysis'),fullfile(root,'atelier','03-vasicek-model'), ...
    fullfile(root,'atelier','04-n-factor-model'),fullfile(root,'atelier','presentation'));
if nargin<1, dataDir=fullfile(root,'data','raw'); end
if nargin<2, outputDir=fullfile(root,'results','generated'); end
screen=get(groot,'ScreenSize');
width=min(1500,max(960,screen(3)-80)); height=min(980,max(640,screen(4)-100));
fig=uifigure('Name','Interest Rate and Credit Risk Models','Position',[screen(1)+40 screen(2)+40 width height]);
layout=uigridlayout(fig,[2 1]); layout.RowHeight={44,'1x'}; layout.Padding=[16 12 16 12]; layout.Tag='vasicek-canvas';
header=uigridlayout(layout,[1 2]); header.Padding=[4 0 4 0]; header.ColumnWidth={'1x',210};
uilabel(header,'Text','Interest Rate & Credit Risk Models','FontSize',20,'FontWeight','bold','Tag','vasicek-heading');
viewChoice=uidropdown(header,'Items',{'Presentation','Full workspace'},'ValueChangedFcn',@changeView);
canvas=uipanel(layout,'BorderType','none','AutoResizeChildren','off','SizeChangedFcn',@resizeViews);
workspace=uipanel(canvas,'BorderType','none','Units','pixels');
presentation=uipanel(canvas,'BorderType','none','Units','pixels');
drawnow; resizeViews([],[]);
workspaceLayout=uigridlayout(workspace,[1 1]); workspaceLayout.Padding=[0 0 0 0];
tabs=uitabgroup(workspaceLayout);
curveTab=uitab(tabs,'Title','Yield curve');
pcaTab=uitab(tabs,'Title','PCA'); vasicekTab=uitab(tabs,'Title','Vasicek');
nFactorTab=uitab(tabs,'Title','N-Factor');
weeklyVasicekTheme(fig); drawnow;
[pca,vasicek,nFactor]=buildWorkspace(pcaTab,vasicekTab,nFactorTab,dataDir,outputDir);
YieldCurvePanel(curveTab,dataDir);
guided=CoursePresentationPanel(presentation,dataDir,fullfile(outputDir,'presentation'),@showWorkspace);
tabs.SelectedTab=pcaTab; weeklyVasicekTheme(fig);
ui=struct('Figure',fig,'Tabs',tabs,'PCATab',pcaTab,'VasicekTab',vasicekTab, ...
    'NFactorTab',nFactorTab,'PCA',pca,'Vasicek',vasicek,'NFactor',nFactor, ...
    'Presentation',guided,'PresentationHost',presentation,'WorkspaceHost',workspace, ...
    'ViewChoice',viewChoice,'ShowWorkspace',@showWorkspace,'ShowPresentation',@showPresentation);
changeView([],[]);

    function changeView(~,~)
        presenting=strcmp(viewChoice.Value,'Presentation');
        presentation.Visible=presenting; workspace.Visible=~presenting;
    end

    function resizeViews(~,~)
        if ~exist('workspace','var') || ~isvalid(workspace), return; end
        bounds=canvas.InnerPosition;
        position=[0 0 max(2,bounds(3)) max(2,bounds(4))];
        workspace.Position=position; presentation.Position=position;
    end

    function showWorkspace()
        viewChoice.Value='Full workspace'; changeView([],[]);
    end

    function showPresentation()
        viewChoice.Value='Presentation'; changeView([],[]);
    end
end

function [pca,vasicek,nFactor]=buildWorkspace(pcaTab,vasicekTab,nFactorTab,dataDir,outputDir)
% Hidden axes briefly have no size. Restore the warning even if a panel fails.
previous=warning('off','MATLAB:handle_graphics:exceptions:SceneNode');
restoreWarning=onCleanup(@() warning(previous));
pca=YieldCurvePCAPanel(pcaTab,dataDir,fullfile(outputDir,'pca-dashboard','runs'));
nFactor=NFactorPanel(nFactorTab,dataDir,fullfile(outputDir,'n-factor','runs'),pca);
vasicek=WeeklyVasicekDashboard(dataDir,fullfile(outputDir,'vasicek-dashboard','runs'),vasicekTab);
drawnow;
end
