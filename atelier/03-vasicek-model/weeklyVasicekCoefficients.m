function [A, B] = weeklyVasicekCoefficients(theta, rbar, sigma, lambda, Delta, nMax)
% Build the bond-price coefficients in equations (6)-(7), one week at a time.
% For maturity n, log(price) = A_n + B_n*r. B_n multiplies today's short rate;
% A_n is the part of the log price that does not depend on today's rate.
%
% Inputs theta and sigma must use the same weekly units as step 1. Delta is
% 1/52 year; nMax is the number of weeks to the longest maturity.
%
% The recursion comes from (4), p_t(n)=E_P[m_(t+1)*p_(t+1)(n-1)], using
% (5), m_(t+1)=exp(-r_t*Delta-0.5*lambda^2-lambda*epsilon), epsilon ~ N(0,1).
% Averaging over that normal shock gives the variance term 0.5*sigma^2*B^2
% and the risk-pricing term -sigma*lambda*B below.
validateattributes(theta, {'double'}, {'scalar','real','finite','>',0,'<',1});
validateattributes(rbar, {'double'}, {'scalar','real','finite'});
validateattributes(sigma, {'double'}, {'scalar','real','finite','nonnegative'});
validateattributes(lambda, {'double'}, {'scalar','real','finite'});
validateattributes(Delta, {'double'}, {'scalar','real','finite','positive'});
validateattributes(nMax, {'double'}, {'scalar','integer','positive'});
% MATLAB counts from 1. Store maturity n at position n+1, so the first entry
% is n=0: a payment made now, whose price is exp(0)=1. The first loop step
% then gives A_1=0 and B_1=-Delta, hence p_t(1)=exp(-r_t*Delta).
A = zeros(1, nMax+1);
B = zeros(1, nMax+1);
for n = 0:nMax-1
    % Both updates use the coefficients at n, not the newly calculated B_(n+1).
    B(n+2) = (1-theta)*B(n+1) - Delta;
    A(n+2) = A(n+1) + theta*rbar*B(n+1) ...
        + 0.5*sigma^2*B(n+1)^2 - sigma*lambda*B(n+1);
end
end
