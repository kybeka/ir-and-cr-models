function result = analyzeVAR1Transition(B,boundaryTolerance)
% Diagnostics for x_t = A + B*x_(t-1) + u_t. This function does not fit B.
if nargin<2, boundaryTolerance=1e-8; end
validateattributes(B,{'numeric'},{'2d','square','nonempty','real','finite'},mfilename,'B');
validateattributes(boundaryTolerance,{'numeric'},{'scalar','real','finite','>=',0,'<',1});
B=full(double(B));
[V,D]=eig(B); values=diag(D);
assert(all(isfinite(values)),'The matrix did not produce finite eigenvalues.');
[~,order]=sort(abs(values),'descend'); values=values(order); V=V(:,order); D=diag(values);
modulus=abs(values); radius=max(modulus); nearBoundary=abs(radius-1)<=boundaryTolerance;
status="Stable";
if nearBoundary
    status="Near unit boundary";
elseif radius>1
    status="Unstable";
end
scale=max(norm(B,'fro'),eps);
condition=cond(V); conditionLimit=1/sqrt(eps);
reliable=isfinite(condition) && condition<=conditionLimit;
% A small eigen-equation residual alone does not establish a usable basis.
eigenResidual=norm(B*V-V*D,'fro')/scale;
eigenReconstruction=[]; eigenError=NaN;
if reliable
    eigenReconstruction=(V*D)/V;
    eigenError=norm(B-eigenReconstruction,'fro')/scale;
end
% Schur remains available when the matrix lacks an independent eigenbasis.
[Q,T]=schur(B,'complex'); schurReconstruction=Q*T*Q';
schurError=norm(B-schurReconstruction,'fro')/scale;
method="Eigenvalue decomposition"; reconstructed=eigenReconstruction; error=eigenError;
note="B = V*D/V. The inverse is evaluated with a linear solve.";
if ~reliable
    method="Schur decomposition"; reconstructed=schurReconstruction; error=schurError;
    note="The eigenvectors are dependent or poorly conditioned. Use B = Q*T*Q'; T can be triangular rather than diagonal.";
end
tableValues=table((1:numel(values))',real(values),imag(values),modulus,modulus<1, ...
    'VariableNames',{'Index','RealPart','ImaginaryPart','Modulus','InsideUnitCircle'});
result=struct('B',B,'Eigenvalues',values,'EigenvalueTable',tableValues,'V',V,'D',D, ...
    'SpectralRadius',radius,'IsStable',radius<1,'Stability',status,'StabilityMargin',1-radius, ...
    'NearUnitBoundary',nearBoundary,'BoundaryTolerance',boundaryTolerance, ...
    'EigenbasisCondition',condition,'EigenbasisConditionLimit',conditionLimit,'EigenbasisReliable',reliable, ...
    'EigenRelationRelativeError',eigenResidual,'EigenReconstruction',eigenReconstruction, ...
    'EigenReconstructionRelativeError',eigenError,'Q',Q,'T',T, ...
    'SchurReconstructionRelativeError',schurError,'DecompositionMethod',method, ...
    'ReconstructedB',reconstructed,'ReconstructionRelativeError',error,'DecompositionNote',note);
end
