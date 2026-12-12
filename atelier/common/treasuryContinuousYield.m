function result = treasuryContinuousYield(quoted,maturities)
% Match the supplied reference's convention; this does not bootstrap par yields.
validateattributes(maturities,{'numeric'},{'row','positive','finite'});
assert(size(quoted,2)==numel(maturities),'One maturity is needed for each yield column.');
h=min(maturities,.5);
assert(all(1+quoted.*h>0 | isnan(quoted),'all'),'A yield cannot be converted with these compounding periods.');
result=log1p(quoted.*h)./h;
end
