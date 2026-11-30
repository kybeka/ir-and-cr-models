function [A, B] = weeklyVasicekCoefficients(theta, rbar, sigma, lambda, Delta, nMax)
% Equations (6)-(7): log(price) = A_n + B_n * r. Index 1 holds maturity n=0.
% Derived from (4), p_t(n)=E_P[m_(t+1)*p_(t+1)(n-1)], and (5),
% m_(t+1)=exp(-r_t*Delta-0.5*lambda^2-lambda*epsilon), with epsilon ~ N(0,1).
% Integrating the normal shock produces the 0.5*sigma^2*B^2 and -sigma*lambda*B terms.
validateattributes(theta, {'double'}, {'scalar','real','finite','>',0,'<',1});
validateattributes(rbar, {'double'}, {'scalar','real','finite'});
validateattributes(sigma, {'double'}, {'scalar','real','finite','nonnegative'});
validateattributes(lambda, {'double'}, {'scalar','real','finite'});
validateattributes(Delta, {'double'}, {'scalar','real','finite','positive'});
validateattributes(nMax, {'double'}, {'scalar','integer','positive'});
A = zeros(1, nMax+1);
B = zeros(1, nMax+1);
for n = 0:nMax-1
    B(n+2) = (1-theta)*B(n+1) - Delta;
    A(n+2) = A(n+1) + theta*rbar*B(n+1) ...
        + 0.5*sigma^2*B(n+1)^2 - sigma*lambda*B(n+1);
end
end
