function checkVAR1Transition
% Known spectra distinguish VAR stability from symmetry and diagonalizability.
root=fileparts(fileparts(mfilename('fullpath'))); folder=fullfile(root,'atelier','04-n-factor-model');
initialPath=path; addpath(folder); cleanup=onCleanup(@() path(initialPath));
scalar=analyzeVAR1Transition(.8);
assert(scalar.IsStable && abs(scalar.SpectralRadius-.8)<1e-14 && scalar.EigenbasisReliable);
negative=analyzeVAR1Transition(-.8); assert(negative.IsStable && negative.Stability=="Stable");
large=analyzeVAR1Transition(1.1); assert(~large.IsStable);
unit=analyzeVAR1Transition(1); assert(~unit.IsStable && unit.NearUnitBoundary);
near=analyzeVAR1Transition(1-5e-9);
assert(near.IsStable && near.Stability=="Near unit boundary" && near.StabilityMargin>0);
zero=analyzeVAR1Transition(zeros(2)); assert(zero.IsStable && zero.ReconstructionRelativeError==0);

V=[1 2;0 1]; D=diag([.9 .4]); B=V*D/V;
f=analyzeVAR1Transition(B);
assert(f.IsStable && max(abs(f.Eigenvalues-[.9;.4]))<1e-12);
assert(f.EigenbasisReliable && norm(f.ReconstructedB-B,'fro')<1e-12);
assert(norm(f.V*f.D*f.V'-B,'fro')>.1,'The example must distinguish inverse from transpose.');
assert(norm(B^12-f.V*(f.D^12)/f.V,'fro')<1e-12);
assert(f.EigenRelationRelativeError<1e-12 && f.SchurReconstructionRelativeError<1e-12);
assert(abs(trace(B)-sum(f.Eigenvalues))<1e-12 && abs(det(B)-prod(f.Eigenvalues))<1e-12);

angle=pi/5; B=.85*[cos(angle) -sin(angle);sin(angle) cos(angle)];
rotation=analyzeVAR1Transition(B);
expected=.85*exp(1i*[angle;-angle]);
assert(rotation.IsStable && max(abs(abs(rotation.Eigenvalues)-.85))<1e-12);
for k=1:numel(expected), assert(min(abs(rotation.Eigenvalues-expected(k)))<1e-12); end
assert(any(abs(imag(rotation.Eigenvalues))>.1));
assert(norm(rotation.Q'*rotation.Q-eye(2),'fro')<1e-12);
assert(norm(rotation.ReconstructedB-B,'fro')<1e-12);

jordan=[.8 1;0 .8]; defective=analyzeVAR1Transition(jordan);
assert(defective.IsStable && ~defective.EigenbasisReliable);
assert(defective.DecompositionMethod=="Schur decomposition" && isempty(defective.EigenReconstruction));
assert(norm(defective.ReconstructedB-jordan,'fro')<1e-12);
three=analyzeVAR1Transition(blkdiag(B,-.6));
assert(three.IsStable && numel(three.Eigenvalues)==3 && abs(three.SpectralRadius-.85)<1e-12);
unstable=analyzeVAR1Transition(diag([.9 .4 1.02]));
assert(~unstable.IsStable && unstable.Stability=="Unstable");
assert(sum(~unstable.EigenvalueTable.InsideUnitCircle)==1);
for input={ones(2,3),[NaN 0;0 1],[Inf 0;0 1],[]}
    rejected=false;
    try
        analyzeVAR1Transition(input{1});
    catch
        rejected=true;
    end
    assert(rejected,'An invalid transition matrix was accepted.');
end
fprintf('PASS: VAR(1) spectra, inverse-based decomposition, complex roots, scalar/three-factor cases, unit boundary, defective matrices and invalid inputs\n');
end
