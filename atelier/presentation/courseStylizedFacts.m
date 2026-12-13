function out = courseStylizedFacts(comparison,blockWeeks)
% Do the fitted models reproduce the stylized facts of Chapter I.2?
%   1. yields are highly correlated across maturities;
%   2. yields are very persistent;
%   3. the term structure of volatility is downward sloping.
% It also shows the level effect of Chapter II.5 (stochastic volatility,
% motivation): the short-rate volatility against
% the short-rate level, which a constant-volatility (Gaussian) model cannot produce.
%
% Data moments use the matched weekly observations. Model moments are implied by
% each model's P dynamics X(t+1) = A + B X(t) + e, Var(e) = Omega, and its yield
% loadings b_n = -B_n / (n Delta):
%   weekly change covariance  b_i' [(B-I) S (B-I)' + Omega] b_j
%   unexpected shock sd       sqrt(b_n' Omega b_n)
%   stationary level sd       sqrt(b_n' S b_n),  S = B S B' + Omega
%   first-order persistence   b_n' B S b_n / (b_n' S b_n)
if nargin<2, blockWeeks=13; end
validateattributes(blockWeeks,{'numeric'},{'scalar','integer','>=',2});
Delta=comparison.Data.Delta; mats=comparison.Maturities(:)'; scale=round(mats/Delta)*Delta;
dates=comparison.Dates(:); Y=comparison.Models(1).Fit.ObservedYields;
pair=days(diff(dates))==7;
dY=diff(Y); dY=dY(pair,:); now=Y([pair;false],:); next=Y([false;pair],:);
persistence=zeros(1,numel(mats));
for j=1:numel(mats)
    x=now(:,j)-mean(now(:,j)); persistence(j)=(x'*(next(:,j)-mean(next(:,j))))/(x'*x);
end
data=struct('ChangeVol_bp',1e4*std(dY,0,1),'LevelSD_pp',100*std(Y,0,1), ...
    'Persistence',persistence,'ChangeCorrelation',corrcoef(dY),'Pairs',sum(pair));
models=struct([]);
for k=1:numel(comparison.Models)
    m=comparison.Models(k); f=m.Fit;
    if k==1, B=m.Dynamics.b; else, B=m.Dynamics.B; end
    Omega=f.Omega; b=-f.BondB./scale; K=size(B,1);
    S=reshape((eye(K^2)-kron(B,B))\Omega(:),K,K); S=(S+S')/2;
    innovationCov=b'*Omega*b; changeCov=b'*((B-eye(K))*S*(B-eye(K))'+Omega)*b;
    levelCov=b'*S*b;
    sd=sqrt(max(0,diag(changeCov)))'; levelSD=sqrt(max(0,diag(levelCov)))';
    item=struct('Key',m.Key,'Name',m.Name,'ChangeVol_bp',1e4*sd,'LevelSD_pp',100*levelSD, ...
        'InnovationVol_bp',1e4*sqrt(max(0,diag(innovationCov)))', ...
        'Persistence',diag(b'*B*S*b)'./levelSD.^2,'ChangeCorrelation',changeCov./(sd'*sd), ...
        'StationaryCovariance',S,'ChangeCovariance',changeCov);
    if k==1, models=item; else, models(k)=item; end
end
% Level effect: non-overlapping blocks of weekly short-rate changes.
r=comparison.Data.ShortRate(:); rd=comparison.Data.Dates(:);
ok=days(diff(rd))==7; change=diff(r); change=change(ok); level=r([false;ok]); when=rd([false;ok]);
nb=floor(numel(change)/blockWeeks); idx=reshape(1:nb*blockWeeks,blockWeeks,nb);
idx=idx(:,all(days(diff(when(idx),1,1))==7,1)); nb=size(idx,2);
blockLevel=100*mean(level(idx),1)'; blockVol=1e4*std(change(idx),0,1)'; blockDate=when(idx(end,:));
correlation=NaN;
if nb>=2 && std(blockLevel)>0 && std(blockVol)>0
    R=corrcoef(blockLevel,blockVol); correlation=R(1,2);
end
low=blockLevel<1;
levelEffect=struct('BlockWeeks',blockWeeks,'Dates',blockDate,'Level_pct',blockLevel,'Vol_bp',blockVol, ...
    'Correlation',correlation,'LowRateMeanVol_bp',mean(blockVol(low)),'HighRateMeanVol_bp',mean(blockVol(~low)), ...
    'LowRateBlocks',sum(low),'VasicekVol_bp',1e4*comparison.Rate.sigma);
levelEffect.VasicekChangeVol_bp=1e4*comparison.Rate.sigma*sqrt(2/(1+comparison.Rate.b));
out=struct('Maturities',mats,'Data',data,'Models',models,'LevelEffect',levelEffect, ...
    'Meaning',"Unconditional data moments against the moments implied by each model's estimated P dynamics");
end
