function ui = CourseDashboard(dataDir,outputDir)
% One course window; each topic owns its controls and results.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'atelier','02-principal-component-analysis'),fullfile(root,'atelier','03-vasicek-model'), ...
    fullfile(root,'atelier','04-n-factor-model'));
if nargin<1, dataDir=fullfile(root,'data','raw'); end
if nargin<2, outputDir=fullfile(root,'results','generated'); end
fig=uifigure('Name','Interest Rate and Credit Risk Models','Position',[40 40 1500 980]);
layout=uigridlayout(fig,[2 1]); layout.RowHeight={44,'1x'}; layout.Padding=[16 12 16 12]; layout.Tag='vasicek-canvas';
header=uigridlayout(layout,[1 2]); header.Padding=[4 0 4 0]; header.ColumnWidth={'1x',180};
uilabel(header,'Text','Interest Rate & Credit Risk Models','FontSize',22,'FontWeight','bold','Tag','vasicek-heading');
uilabel(header,'Text','Course atelier','HorizontalAlignment','right');
tabs=uitabgroup(layout);
pcaTab=uitab(tabs,'Title','PCA'); vasicekTab=uitab(tabs,'Title','Vasicek');
svTab=uitab(tabs,'Title','Stochastic Volatility'); nFactorTab=uitab(tabs,'Title','N-Factor');
placeholder(svTab,'Stochastic volatility','TODO');
weeklyVasicekTheme(fig); drawnow;
pca=YieldCurvePCAPanel(pcaTab,dataDir,fullfile(outputDir,'pca-dashboard','runs'));
nFactor=NFactorPanel(nFactorTab,dataDir,fullfile(outputDir,'n-factor','runs'),pca);
vasicek=WeeklyVasicekDashboard(dataDir,fullfile(outputDir,'vasicek-dashboard','runs'),vasicekTab);
tabs.SelectedTab=pcaTab; weeklyVasicekTheme(fig);
ui=struct('Figure',fig,'Tabs',tabs,'PCATab',pcaTab,'VasicekTab',vasicekTab, ...
    'StochasticVolatilityTab',svTab,'NFactorTab',nFactorTab,'PCA',pca,'Vasicek',vasicek,'NFactor',nFactor);
end

function placeholder(parent,title,message)
layout=uigridlayout(parent,[4 1]); layout.RowHeight={32,28,28,'1x'}; layout.Padding=[28 28 28 28];
uilabel(layout,'Text',title,'FontSize',20,'FontWeight','bold','Tag','vasicek-heading');
uilabel(layout,'Text',message,'FontSize',14);
end
