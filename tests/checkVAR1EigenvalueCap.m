function checkVAR1EigenvalueCap
% Known matrices test selective clipping and the original/applied audit trail.
root=fileparts(fileparts(mfilename('fullpath'))); initialPath=path;
addpath(fullfile(root,'atelier','04-n-factor-model'),fullfile(root,'atelier','03-vasicek-model'));
restorePath=onCleanup(@() path(initialPath));
B=diag([1.2 .98 -1.1]); f=capVAR1Eigenvalues(B);
assert(f.Enabled && f.ChangedCount==2 && f.WasAdjusted);
assert(isequal(f.OriginalB,B) && ~f.Original.IsStable && f.Applied.IsStable);
assert(norm(f.B-diag([.95 .98 -.95]),'fro')<1e-12);
assert(abs(f.Applied.SpectralRadius-.98)<1e-12, ...
    'A stable root between .95 and 1 must not be clipped.');
assert(f.TargetSpectrumError<1e-12);
stable=[.98 .1;0 .8]; unchanged=capVAR1Eigenvalues(stable);
assert(isequal(unchanged.B,stable) && ~unchanged.WasAdjusted);
disabled=capVAR1Eigenvalues(B,.95,false);
assert(isequal(disabled.B,B) && disabled.ChangedCount==0 && ~disabled.Applied.IsStable);
negative=capVAR1Eigenvalues(-1.4); assert(abs(negative.B+.95)<1e-12);

V=[1 2;0 1]; B=V*diag([1.2 .7])/V;
nonnormal=capVAR1Eigenvalues(B);
assert(nonnormal.Method=="Eigenvalue decomposition");
assert(norm(nonnormal.B-V*diag([.95 .7])/V,'fro')<1e-12);
angle=pi/3; B=1.3*[cos(angle) -sin(angle);sin(angle) cos(angle)];
rotation=capVAR1Eigenvalues(B);
assert(isreal(rotation.B) && norm(rotation.B-(.95/1.3)*B,'fro')<1e-12);
assert(rotation.ChangedCount==2 && abs(rotation.Applied.SpectralRadius-.95)<1e-12);
changes=rotation.EigenvalueChanges;
assert(max(abs(changes.TargetEigenvalue./abs(changes.TargetEigenvalue)- ...
    changes.OriginalEigenvalue./abs(changes.OriginalEigenvalue)))<1e-12);
jordan=capVAR1Eigenvalues([1.2 1;0 1.2]);
assert(jordan.Method=="Real Schur blocks" && jordan.Applied.IsStable && isreal(jordan.B));
assert(norm(jordan.B-[.95 1;0 .95],'fro')<1e-12);
unit=capVAR1Eigenvalues(diag([1 1.2]));
assert(unit.ChangedCount==1 && ~unit.Applied.IsStable && unit.Applied.NearUnitBoundary);
assert(norm(unit.B-diag([1 .95]),'fro')<1e-12);
for cap=[0 1 NaN]
    rejected=false;
    try
        capVAR1Eigenvalues(B,cap);
    catch
        rejected=true;
    end
    assert(rejected,'An invalid cap was accepted.');
end
fig=uifigure('Name','N-Factor cap check','Position',[80 80 1200 800]); closeUI=onCleanup(@() delete(fig));
layout=uigridlayout(fig,[1 1]); tabs=uitabgroup(layout); tab=uitab(tabs,'Title','N-Factor');
ui=NFactorPanel(tab); useOriginalModelSetup(ui); assert(ui.CapEigenvalues.Value && isempty(ui.EstimationTab.UserData));
prepared=ui.PrepareTransition(diag([1.2 .98]));
assert(norm(prepared.B-diag([.95 .98]),'fro')<1e-12);
assert(isequal(ui.EstimationTab.UserData.OriginalB,diag([1.2 .98])));
assert(contains(ui.TransitionDetail.Text,'Original: Unstable') && contains(ui.TransitionDetail.Text,'Applied: Stable'));
assert(height(ui.TransitionTable.Data)==2 && strcmp(ui.TransitionTable.Visible,'on'));
ui.UpdateVolatility([-1 -2;0 -1],eye(2)*1e-6,[1 2],1/52);
assert(~isempty(ui.VolatilityTab.UserData));
ui.CapEigenvalues.Value=false; feval(ui.CapEigenvalues.ValueChangedFcn,ui.CapEigenvalues,[]);
assert(isequal(ui.EstimationTab.UserData.B,diag([1.2 .98])));
assert(isempty(ui.VolatilityTab.UserData) && isempty(ui.VolatilityAxes.Children));
ui.CapEigenvalues.Value=true; feval(ui.CapEigenvalues.ValueChangedFcn,ui.CapEigenvalues,[]);
assert(ui.EstimationTab.UserData.Applied.IsStable && ui.EstimationTab.UserData.ChangedCount==1);
ui.ClearTransition(); assert(isempty(ui.EstimationTab.UserData) && strcmp(ui.TransitionTable.Visible,'off'));
fprintf('PASS: selective .95 cap, original/applied matrices, negative/complex roots, eigenbasis and Schur reconstruction, unit roots, UI toggle and stale-curve clearing\n');
end
