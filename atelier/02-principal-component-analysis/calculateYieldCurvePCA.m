function model = calculateYieldCurvePCA(Y,K,signConvention)
% Y contains yield levels or changes in percentage points, as in the course PCA.
validateattributes(Y,{'numeric'},{'2d','real','finite','nonempty'});
if nargin<3, signConvention='Original'; end
Y=double(Y);
assert(size(Y,1)>=2,'PCA needs at least two observations.');
validateattributes(K,{'numeric'},{'scalar','integer','>=',1,'<=',size(Y,2)});
average=mean(Y,1); centered=Y-average; covariance=cov(centered);
[A,L]=eig(covariance); [eigenvalues,order]=sort(diag(L),'descend'); A=A(:,order);
assert(sum(eigenvalues)>0,'The selected data has no variation to explain.');
% Eigenvector signs are arbitrary; keep the lecture script's sign convention.
if sum(A(:,1))<0, A(:,1)=-A(:,1); end
if size(A,2)>=2 && A(1,2)<0, A(:,2)=-A(:,2); end
if size(A,2)>=3 && A(end,3)<0, A(:,3)=-A(:,3); end
if strcmp(signConvention,'Reference')
    if size(A,2)>=2 && A(1,2)<A(end,2), A(:,2)=-A(:,2); end
    if size(A,2)>=3 && A(1,3)+A(end,3)<2*mean(A(2:end-1,3)), A(:,3)=-A(:,3); end
end
explained=eigenvalues/sum(eigenvalues); scores=centered*A;
reconstructed=scores(:,1:K)*A(:,1:K)'+average;
model=struct('Mean',average,'Covariance',covariance,'Loadings',A,'Eigenvalues',eigenvalues, ...
    'Explained',explained,'Cumulative',cumsum(explained),'Scores',scores, ...
    'Reconstructed',reconstructed,'RMSE_bp',100*sqrt(mean((Y-reconstructed).^2,1)));
end
