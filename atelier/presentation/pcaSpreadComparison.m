function out = pcaSpreadComparison(pca)
% Compare PCA factor histories with the usual yield-curve measures:
% the average yield (level), the long-minus-short term spread (slope) and the
% butterfly 2*mid - short - long (curvature). The scores project yield levels
% onto the main PCA weights, as in the presentation's factor history.
if isfield(pca,'LevelYields')
    dates=pca.LevelDates; Y=pca.LevelYields;
elseif isfield(pca,'LevelScores')
    dates=pca.LevelDates; Y=pca.LevelScores*pca.Loadings'+pca.LevelMean;
else
    dates=pca.Dates; Y=pca.Levels;
end
assert(size(pca.Loadings,2)>=3,'The spread comparison needs three PCA components.');
assert(size(Y,1)>=4 && all(isfinite(Y),'all'),'The spread comparison needs at least four complete curves.');
m=pca.Maturities(:)';
[~,s]=min(m); [~,l]=min(abs(m-10)); [~,mid]=min(abs(m-2));
assert(numel(unique([s mid l]))==3,'The spread comparison needs a short, a middle and a long maturity.');
names=label(m([s mid l]));
scores=(Y-mean(Y,1))*pca.Loadings(:,1:3);
measures=[mean(Y(:,[s mid l]),2), Y(:,l)-Y(:,s), 2*Y(:,mid)-Y(:,s)-Y(:,l)];
C=corrcoef([scores measures]); cross=C(1:3,4:6);
out=struct('Dates',dates,'Scores',scores,'Measures',measures, ...
    'Factors',{{'PC1 · level','PC2 · slope','PC3 · curvature'}}, ...
    'Names',{{sprintf('Average of %s, %s and %s yields',names{:}), ...
    sprintf('Term spread %s − %s',names{3},names{1}), ...
    sprintf('Butterfly 2×%s − %s − %s',names{2},names{1},names{3})}}, ...
    'MaturitiesUsed',m([s mid l]),'Correlation',diag(cross)','CrossCorrelation',cross, ...
    'Units',"Percentage points; scores use the same units as the yields");
end

function names=label(m)
names=cell(1,numel(m));
for k=1:numel(m)
    if m(k)<1, names{k}=sprintf('%gM',round(12*m(k))); else, names{k}=sprintf('%gY',m(k)); end
end
end
