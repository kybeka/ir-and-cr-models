function useOriginalModelSetup(ui)
% Old regression checks deliberately keep their original GSW inputs.
if isfield(ui,'Vasicek')
    if isfield(ui,'ShowWorkspace'), ui.ShowWorkspace(); end
    useOriginalModelSetup(ui.PCA); useOriginalModelSetup(ui.NFactor); useOriginalModelSetup(ui.Vasicek);
elseif isfield(ui,'DataSource')
    ui.DataSource.Value='GSW'; feval(ui.DataSource.ValueChangedFcn,ui.DataSource,[]);
    ui.RateEstimator.Value='Plain OLS'; ui.Refit([],[]);
elseif isfield(ui,'CapEigenvalues')
    ui.Source.Value='GSW'; ui.Estimator.Value='Plain OLS';
    feval(ui.Source.ValueChangedFcn,ui.Source,[]);
elseif isfield(ui,'Mode')
    ui.Source.Value='GSW'; ui.From.Value=datetime(1982,1,1); ui.To.Value=datetime(2026,11,1);
    ui.MaxMaturity.Value=10; ui.Mode.Value=0;
    feval(ui.Source.ValueChangedFcn,ui.Source,[]); ui.Run([],[]);
end
end
