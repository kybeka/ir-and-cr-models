function result = capVAR1Eigenvalues(B,cap,enabled)
% Post-fit rule: only roots with |lambda| > 1 move to the requested magnitude.
if nargin<2, cap=.95; end
if nargin<3, enabled=true; end
validateattributes(cap,{'numeric'},{'scalar','real','finite','>',0,'<',1});
validateattributes(enabled,{'logical'},{'scalar'});
original=analyzeVAR1Transition(B); B=original.B;
target=original.Eigenvalues; changed=enabled & (abs(target)>1);
target(changed)=cap*target(changed)./abs(target(changed));
appliedB=B; method="No adjustment"; imaginaryResidual=0;
if any(changed)
    if original.EigenbasisReliable
        candidate=(original.V*diag(target))/original.V;
        imaginaryResidual=norm(imag(candidate),'fro')/max(norm(candidate,'fro'),eps);
        if imaginaryResidual<=1e-10
            appliedB=real(candidate); method="Eigenvalue decomposition";
        else
            appliedB=capSchurBlocks(B,cap); method="Real Schur blocks";
        end
    else
        appliedB=capSchurBlocks(B,cap); method="Real Schur blocks";
    end
end
applied=original;
if any(changed), applied=analyzeVAR1Transition(appliedB); end
% Pair measured roots with their targets for the before/after audit table.
remaining=applied.Eigenvalues; matched=complex(zeros(size(target)));
for k=1:numel(target)
    [~,pick]=min(abs(remaining-target(k)));
    matched(k)=remaining(pick); remaining(pick)=[];
end
changes=table(original.Eigenvalues,abs(original.Eigenvalues),target,matched,abs(matched),changed, ...
    'VariableNames',{'OriginalEigenvalue','OriginalModulus','TargetEigenvalue','AppliedEigenvalue','AppliedModulus','Changed'});
note="No roots have magnitude above one; the matrix is unchanged.";
if any(changed)
    note="Post-fit adjustment; the original estimate and its stability result are retained.";
elseif ~enabled
    note="Cap disabled. The applied matrix is the original estimate.";
end
if applied.NearUnitBoundary
    note=note+" A root at or near the unit boundary remains. The rule uses |lambda| > 1 strictly.";
end
result=struct('B',appliedB,'OriginalB',B,'Original',original,'Applied',applied, ...
    'Enabled',enabled,'Cap',cap,'Threshold',1,'ChangedCount',sum(changed),'WasAdjusted',any(changed), ...
    'EigenvalueChanges',changes,'Method',method,'ImaginaryResidual',imaginaryResidual, ...
    'TargetSpectrumError',max(abs(matched-target)),'Note',note);
end

function adjusted=capSchurBlocks(B,cap)
% Real Schur blocks preserve conjugate pairs without inverting a poor basis.
[Q,T]=schur(B,'real'); k=1;
while k<=size(T,1)
    if k<size(T,1) && T(k+1,k)~=0
        rows=k:k+1; block=T(rows,rows); radius=max(abs(eig(block)));
        if radius>1, T(rows,rows)=block*(cap/radius); end
        k=k+2;
    else
        value=T(k,k);
        if abs(value)>1, T(k,k)=cap*sign(value); end
        k=k+1;
    end
end
adjusted=Q*T*Q';
end
