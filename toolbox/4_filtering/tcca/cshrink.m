% [Cstar, gamma, T] = cshrink(X)
%
% Shrinkage covariance estimate with the 'optimal' parameter (Ledoit & Wolf 2004; Schäfer & Strimmer 2005).
% Port of cshrink.m from Homer3's tcca_glm folder, itself a reduced form of clsutil_shrinkage from the BBCI toolbox
% (https://github.com/bbci/bbci_public; MIT license, licenses/BBCI_LICENSE.txt). X: features x samples.
% One change: the Homer3 file refers to opt.Verbose, which is undefined there, so a gamma outside [0, 1] stopped with an
% error; here gamma is clamped to [0, 1] as the code intends, without the warning.
function [Cstar, gamma, T] = cshrink(X)
    [p, n] = size(X);
    Xn = X - repmat(mean(X,2), [1 n]);
    S = Xn*Xn';
    Xn2 = Xn.^2;
    idxdiag = 1:p+1:p*p;
    nu = mean(S(idxdiag));
    T = nu*eye(p,p);
    V = 1/(n-1) * (Xn2 * Xn2' - S.^2/n);
    gamma = n * sum(sum(V)) / sum(sum((S - T).^2));
    if gamma > 1
        gamma = 1;
    elseif gamma < 0
        gamma = 0;
    end
    Cstar = (gamma*T + (1-gamma)*S) / (n-1);
end
