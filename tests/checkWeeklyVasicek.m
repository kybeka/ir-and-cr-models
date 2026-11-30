function checkWeeklyVasicek
% Check the weekly exercise without rerunning PCA or the video export.
root = fileparts(fileparts(mfilename('fullpath')));
script = fullfile(root, 'atelier', '03-vasicek-model', 'WeeklyVasicek.m');
% The script clears its workspace. Run it in the base workspace so it cannot
% clear this test function's variables, then check the values it leaves there.
evalin('base', ['run(''', strrep(script, '''', ''''''), ''');']);
% Check the weekly spacing separately from the actual source dates on holidays.
evalin('base', "assert(Delta==1/52 && all(weekday(dates)==6));");
evalin('base', "assert(all(days(pairEnd-pairStart)==7));");
evalin('base', "assert(all(days(dates-Weekly.SourceDate)>=0 & days(dates-Weekly.SourceDate)<=4));");
evalin('base', "assert(all(isfinite([a b sigma theta rbar])) && sigma>0);");
evalin('base', "assert(abs(a-theta*rbar)<1e-12 && abs(b-(1-theta))<1e-12);");
% Fitting changes instead of levels must give the same equation (3) estimates.
evalin('base', "changeFit = X \ (rNext-rt); assert(norm(changeFit-[theta*rbar; -theta])<1e-10);");
evalin('base', "assert(norm(X'*residual)<1e-10);");
% Check the degrees-of-freedom correction and the half-life calculation.
evalin('base', "assert(abs(sigma2-sum(residual.^2)/(nPairs-2))<1e-15);");
evalin('base', "assert(abs(b^halfLifeWeeks-0.5)<1e-12);");
% Annual equivalents must recover the original weekly dynamics.
evalin('base', "assert(abs(exp(-kappaYearExact*Delta)-b)<1e-12);");
evalin('base', "assert(abs(sigmaYearOU^2*(1-b^2)/(2*kappaYearExact)-sigma2)<1e-15);");
evalin('base', "assert(abs(thetaOneYear-(1-b^52))<1e-12);");
evalin('base', "assert(abs(sigmaOneYear^2-sigma2*sum(b.^(2*(0:51))))<1e-15);");
evalin('base', "saved = readtable(fullfile(outputDir,'weekly_estimates.csv')); assert(abs(saved.theta-theta)<1e-12);");
% Save the charts for inspection even though the test closes the windows.
outputDir = evalin('base', 'outputDir');
rateFigure = findall(groot, 'Type', 'figure', 'Name', 'Weekly Vasicek: 1-month Treasury rate');
errorFigure = findall(groot, 'Type', 'figure', 'Name', 'Weekly Vasicek: regression checks');
exportgraphics(rateFigure, fullfile(outputDir, 'weekly_rates.png'), 'Resolution', 120);
exportgraphics(errorFigure, fullfile(outputDir, 'weekly_regression_checks.png'), 'Resolution', 120);
close all;
fprintf('PASS: weekly dates, equation (3), regression, saved estimates, and half-life\n');
end
