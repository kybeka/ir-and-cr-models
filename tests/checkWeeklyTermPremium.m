function checkWeeklyTermPremium
root = fileparts(fileparts(mfilename('fullpath')));
modelDir = fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir);
cleanup = onCleanup(@() rmpath(modelDir));
evalin('base',['run(''',strrep(fullfile(modelDir,'WeeklyTermPremium.m'),'''',''''''),''');']);
evalin('base',"assert(max(abs(parts.modelYield-yHat),[],'all')<1e-12);");
evalin('base',"assert(max(abs(parts.exactRate+parts.exactPremium-yHat),[],'all')<1e-12);");
evalin('base',"assert(max(abs(parts.averageRate+parts.approxPremium-yHat),[],'all')<1e-12);");
evalin('base',"assert(max(abs(parts.exactPremium-parts.premiumFormula),[],'all')<1e-12);");
evalin('base',"assert(max(abs(parts.approxPremium-(parts.exactPremium-parts.convexity)),[],'all')<1e-12);");
evalin('base',"assert(all(parts.convexity>=-1e-12,'all'));");
evalin('base',"assert(max(max(parts.exactPremium)-min(parts.exactPremium))<1e-12);");

% Independently calculate the mean and variance of the sum of future rates.
theta = 0.04; rbar = 0.03; sigma = 0.002; Delta = 1/52;
r = [0.01;0.06]; lambda = -0.1; maturities = [1,52,520];
p = weeklyVasicekDecomposition(r,theta,rbar,sigma,lambda,Delta,maturities);
for j = 1:numel(maturities)
    n = maturities(j);
    expectedAverage = mean(rbar+(r-rbar)*(1-theta).^(0:n-1),2);
    % Shock j contributes to rates j,...,n-1; its weight is a geometric sum.
    shockWeights = sigma*(1-(1-theta).^(1:n-1))/theta;
    sumVariance = sum(shockWeights.^2);
    exactFromNormalSum = expectedAverage-0.5*Delta*sumVariance/n;
    assert(max(abs(p.averageRate(:,j)-expectedAverage))<1e-12);
    assert(max(abs(p.exactRate(:,j)-exactFromNormalSum))<1e-12);
end
assert(max(abs(p.exactPremium(:,1)))<1e-12); % one week: no uncertain future rate to price
p0 = weeklyVasicekDecomposition(r,theta,rbar,sigma,0,Delta,maturities);
assert(max(abs(p0.exactPremium),[],'all')<1e-12);
assert(all(p0.approxPremium<=1e-12,'all')); % the approximation retains the convexity gap
det = weeklyVasicekDecomposition(r,theta,rbar,0,lambda,Delta,maturities);
assert(max(abs(det.convexity),[],'all')<1e-12);
assert(max(abs(det.exactPremium),[],'all')<1e-12);
close all;
fprintf('PASS: both decompositions, normal-sum formula, constant premium, and limiting cases\n');
end
