function checkWeeklyBondPricing
root = fileparts(fileparts(mfilename('fullpath')));
modelDir = fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir);
cleanup = onCleanup(@() rmpath(modelDir));
evalin('base',['run(''',strrep(fullfile(modelDir,'WeeklyBondPricing.m'),'''',''''''),''');']);
evalin('base',"assert(Delta==1/52 && nWeeks(end)==520);");
evalin('base',"assert(abs(A(2))<1e-14 && abs(B(2)+Delta)<1e-14);");
evalin('base',"assert(abs(exp(A(2)+B(2)*rPricing(end))-exp(-Delta*rPricing(end)))<1e-14);");
evalin('base',"assert(fittedMSE<priceMSE(0));");
evalin('base',"assert(priceMSE(lambda-0.001)>fittedMSE && priceMSE(lambda+0.001)>fittedMSE);");
evalin('base',"assert(norm(logPHat-(logP0+lambda*logPSensitivity),'fro')<1e-10);");
evalin('base',"assert(max(abs(exp(-yHat.*tau)-pHat),[],'all')<1e-12);");
evalin('base',"assert(all(sourceDates==G.Date(row(weeklyRow))));");
% Different starting values should find the same fitted price loss.
evalin('base',"[~,otherLoss] = fminsearch(priceMSE,1,options); assert(abs(otherLoss-fittedMSE)<1e-10);");
evalin('base',"[~,otherLoss] = fminsearch(priceMSE,-1,options); assert(abs(otherLoss-fittedMSE)<1e-10);");
% Check the recursion against direct discounted sums for deterministic rates.
theta = 0.07; rbar = 0.03; r0 = 0.05; Delta = 1/52; n = 520;
[A,B] = weeklyVasicekCoefficients(theta,rbar,0,0,Delta,n);
ratePath = rbar+(r0-rbar)*(1-theta).^(0:n-1);
assert(abs(A(end)+B(end)*r0+Delta*sum(ratePath))<1e-12);
% For two weeks, integrate the normal next-period rate analytically.
sigma = 0.002; lambda = -0.1;
[A,B] = weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,2);
directLogPrice = -Delta*r0-Delta*(theta*rbar+(1-theta)*r0-sigma*lambda) ...
    +0.5*Delta^2*sigma^2;
assert(abs(A(end)+B(end)*r0-directLogPrice)<1e-14);
% Equation (5), evaluated for each possible standard normal shock.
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
