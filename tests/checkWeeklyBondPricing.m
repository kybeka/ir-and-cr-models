function checkWeeklyBondPricing
% Check the pricing equations as well as the fitted results. These examples
% use known prices, so a mistake in the recursion need not pass unnoticed.
root = fileparts(fileparts(mfilename('fullpath')));
modelDir = fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir);
cleanup = onCleanup(@() rmpath(modelDir));
% Keep the script's clear command away from this function's workspace.
evalin('base',['run(''',strrep(fullfile(modelDir,'WeeklyBondPricing.m'),'''',''''''),''');']);
% A one-week bond must cost exp(-r*Delta), whatever lambda is.
evalin('base',"assert(Delta==1/52 && nWeeks(end)==520);");
evalin('base',"assert(abs(A(2))<1e-14 && abs(B(2)+Delta)<1e-14);");
evalin('base',"assert(abs(exp(A(2)+B(2)*rPricing(end))-exp(-Delta*rPricing(end)))<1e-14);");
% Fitting lambda should beat zero, and small moves either side should be worse.
evalin('base',"assert(fittedMSE<priceMSE(0));");
evalin('base',"assert(priceMSE(lambda-0.001)>fittedMSE && priceMSE(lambda+0.001)>fittedMSE);");
% Check the shortcut used during fitting against the full recursion, then check
% that converting prices to yields and back gives the same prices.
evalin('base',"assert(norm(logPHat-(logP0+lambda*logPSensitivity),'fro')<1e-10);");
evalin('base',"assert(max(abs(exp(-yHat.*tau)-pHat),[],'all')<1e-12);");
evalin('base',"assert(all(sourceDates==G.Date(row(weeklyRow))));");
% Different starting values should find the same fitted price loss.
evalin('base',"[~,otherLoss] = fminsearch(priceMSE,1,options); assert(abs(otherLoss-fittedMSE)<1e-10);");
evalin('base',"[~,otherLoss] = fminsearch(priceMSE,-1,options); assert(abs(otherLoss-fittedMSE)<1e-10);");
% With sigma=0 there are no random shocks: just add up the future rates and
% discount. This gives an independent check over all 520 weekly steps.
theta = 0.07; rbar = 0.03; r0 = 0.05; Delta = 1/52; n = 520;
[A,B] = weeklyVasicekCoefficients(theta,rbar,0,0,Delta,n);
ratePath = rbar+(r0-rbar)*(1-theta).^(0:n-1);
assert(abs(A(end)+B(end)*r0+Delta*sum(ratePath))<1e-12);
% For a two-week bond, only next week's rate is random. Its normal distribution
% lets us calculate the expected price directly, without the recursion.
sigma = 0.002; lambda = -0.1;
[A,B] = weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,2);
directLogPrice = -Delta*r0-Delta*(theta*rbar+(1-theta)*r0-sigma*lambda) ...
    +0.5*Delta^2*sigma^2;
assert(abs(A(end)+B(end)*r0-directLogPrice)<1e-14);
% Now write equation (5) explicitly and evaluate equation (4) by integration.
% This checks that the pricing kernel and the recursion give the same price.
pricingKernel = @(epsilon) exp(-r0*Delta-0.5*lambda^2-lambda*epsilon);
nextRate = @(epsilon) theta*rbar+(1-theta)*r0+sigma*epsilon;
nextBondPrice = @(epsilon) exp(-Delta*nextRate(epsilon));
normalDensity = @(epsilon) exp(-epsilon.^2/2)/sqrt(2*pi);
% Equation (4): integrate m_(t+1)*p_(t+1)(1) under the physical probability.
% The omitted standard-normal probability outside +/-10 is below 2e-23.
equation4Price = integral(@(epsilon) pricingKernel(epsilon).*nextBondPrice(epsilon) ...
    .*normalDensity(epsilon),-10,10,'AbsTol',1e-12,'RelTol',1e-12);
assert(abs(exp(A(end)+B(end)*r0)-equation4Price)<1e-12);
close all;
fprintf('PASS: equations (4)-(5) by integration, weekly recursion, discounting, lambda fit, and yield conversion\n');
end
