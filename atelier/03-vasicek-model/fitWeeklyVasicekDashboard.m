function model = fitWeeklyVasicekDashboard(dataDir,settings)
% Convenience call for both stages. Each stage is also usable on its own.
estimate=estimateWeeklyVasicek(dataDir,settings);
model=priceWeeklyVasicek(dataDir,estimate,settings);
end
