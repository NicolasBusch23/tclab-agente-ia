scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));
runFiles = { ...
    fullfile(scriptDirectory, 'datos_parte1_u20pct.mat'), ...
    fullfile(scriptDirectory, 'datos_parte1_u15pct.mat'), ...
    fullfile(scriptDirectory, 'datos_parte1_u15_pct_20261216_035549.mat'), ...
    fullfile(scriptDirectory, 'datos_parte1_u10_pct_20261216_062131.mat')};
runs = cell(size(runFiles));
for k = 1:numel(runFiles)
    loaded = load(runFiles{k}, 'datos');
    runs{k} = loaded.datos;
end

parametersNominal = struct('mass_kg', 3.2e-3, ...
    'heatCapacity_J_per_kgK', 500, ...
    'convection_W_per_m2K', 2, ...
    'area_m2', 1.2e-3, ...
    'emissivity', 0.9, ...
    'stefanBoltzmann_W_per_m2K4', 5.67e-8, ...
    'heater_W_per_pct', 0.01);
fitNames = {'convection_W_per_m2K', 'heater_W_per_pct'};
fitLabels = {'h', 'K_u'};
fitNominal = [parametersNominal.convection_W_per_m2K, ...
    parametersNominal.heater_W_per_pct];
fitLower = [1.0, 0.005];
fitUpper = [3.0, 0.020];

[nominalPredictions, nominalRmseByRun, nominalRmse] = ...
    simulateRuns(parametersNominal, runs);

sensitivityScale = [-0.10 0.10];
sensitivityRmse = zeros(numel(fitNames), numel(sensitivityScale));
for i = 1:numel(fitNames)
    for j = 1:numel(sensitivityScale)
        perturbed = parametersNominal;
        perturbed.(fitNames{i}) = fitNominal(i)*(1 + sensitivityScale(j));
        [~, ~, sensitivityRmse(i, j)] = simulateRuns(perturbed, runs);
    end
end

options = optimset('Display', 'off', 'MaxIter', 400, ...
    'MaxFunEvals', 1000, 'TolX', 1e-8, 'TolFun', 1e-8);
initialLogParameters = log(fitNominal);
objective = @(logParameters) boundedCost(logParameters, ...
    fitLower, fitUpper, parametersNominal, fitNames, runs);
fittedLogParameters = fminsearch(objective, initialLogParameters, options);
fitValues = exp(fittedLogParameters);
parametersFitted = parametersNominal;
for i = 1:numel(fitNames)
    parametersFitted.(fitNames{i}) = fitValues(i);
end
[fittedPredictions, fittedRmseByRun, fittedRmse] = ...
    simulateRuns(parametersFitted, runs);

fitResults = struct('parametersNominal', parametersNominal, ...
    'parametersFitted', parametersFitted, ...
    'adjustedParameterNames', {fitNames}, ...
    'sensitivityScale', sensitivityScale, ...
    'sensitivityRmse_C', sensitivityRmse, ...
    'nominalRmse_C', nominalRmse, ...
    'fittedRmse_C', fittedRmse, ...
    'nominalRmseByRun_C', nominalRmseByRun, ...
    'fittedRmseByRun_C', fittedRmseByRun, ...
    'inputLevels_pct', cellfun(@(d) d.uTest_pct, runs), ...
    'durations_s', cellfun(@(d) d.t_s(end), runs), ...
    'independentInputLevels', numel(unique(cellfun(@(d) ...
        d.uTest_pct, runs))));
save(fullfile(scriptDirectory, 'modelo_no_lineal_parte1.mat'), ...
    'fitResults', 'runs', 'nominalPredictions', 'fittedPredictions');

fprintf(['Modelo no lineal P1, RMSE conjunto: nominal = %.3f °C, ', ...
    'ajustado = %.3f °C; dos parametros ajustados de siete nominales.\n'], ...
    nominalRmse, fittedRmse);
for i = 1:numel(fitNames)
    fprintf(['Sensibilidad %s: RMSE con -10%% = %.3f °C, ', ...
        'con +10%% = %.3f °C.\n'], fitLabels{i}, ...
        sensitivityRmse(i, 1), sensitivityRmse(i, 2));
end
fprintf('Ajuste: h = %.5g W/(m^2 K), K_u = %.5g W/%%.\n', ...
    parametersFitted.convection_W_per_m2K, ...
    parametersFitted.heater_W_per_pct);
for k = 1:numel(runs)
    fprintf(['u = %.1f%%, t = %.1f s: RMSE nominal = %.3f °C, ', ...
        'ajustado = %.3f °C.\n'], runs{k}.uTest_pct, ...
        runs{k}.t_s(end), nominalRmseByRun(k), fittedRmseByRun(k));
end
fprintf(['El ajuste usa las corridas al 10%%, 15%% y 20%%; es una evaluacion ', ...
    'intramuestra, no una validacion independiente.\n']);

fig = figure('Color', 'w');
tiledlayout(fig, numel(runs), 1);
for k = 1:numel(runs)
    nexttile;
    plot(runs{k}.t_s, runs{k}.T1_C, 'k-', 'LineWidth', 1.0);
    hold on;
    plot(runs{k}.t_s, nominalPredictions{k}, 'r--', 'LineWidth', 1.1);
    plot(runs{k}.t_s, fittedPredictions{k}, 'b-', 'LineWidth', 1.1);
    ylabel('T_1 (°C)');
    title(sprintf('Entrada %g%%; adquisicion %.0f s', ...
        runs{k}.uTest_pct, runs{k}.t_s(end)));
    legend('Medicion', 'Balance nominal', 'Balance ajustado', ...
        'Location', 'southeast');
    grid on;
end
xlabel('Tiempo (s)');
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte1_modelo_no_lineal.pdf'), 'ContentType', 'vector');

function cost = boundedCost(logParameters, lower, upper, ...
    nominal, fitNames, runs)
values = exp(logParameters);
if any(~isfinite(values)) || any(values < lower) || any(values > upper)
    distance = max(lower - values, 0) + max(values - upper, 0);
    cost = 1e12 + sum(distance.^2)*1e10;
    return;
end
parameters = nominal;
for index = 1:numel(fitNames)
    parameters.(fitNames{index}) = values(index);
end
[~, ~, rmse] = simulateRuns(parameters, runs);
cost = rmse^2*sum(cellfun(@(d) numel(d.t_s), runs));
end

function [predictions, rmseByRun, rmseCombined] = ...
    simulateRuns(parameters, runs)
predictions = cell(size(runs));
rmseByRun = zeros(size(runs));
sumSquaredError = 0;
sampleCount = 0;
for index = 1:numel(runs)
    data = runs{index};
    ambientK = data.Ta_C + 273.15;
    initialK = data.T1_C(1) + 273.15;
    inputPct = data.uTest_pct;
    heatCapacity = parameters.mass_kg*parameters.heatCapacity_J_per_kgK;
    area = parameters.area_m2;
    hA = parameters.convection_W_per_m2K*area;
    radiation = parameters.emissivity* ...
        parameters.stefanBoltzmann_W_per_m2K4*area;
    heaterPower = parameters.heater_W_per_pct*inputPct;
    ode = @(~, temperatureK) ...
        (hA*(ambientK - temperatureK) + ...
        radiation*(ambientK^4 - temperatureK^4) + heaterPower) / ...
        heatCapacity;
    options = odeset('RelTol', 1e-7, 'AbsTol', 1e-8);
    [~, temperatureK] = ode45(ode, data.t_s, initialK, options);
    prediction = temperatureK - 273.15;
    predictions{index} = prediction;
    residual = prediction - data.T1_C;
    rmseByRun(index) = sqrt(mean(residual.^2));
    sumSquaredError = sumSquaredError + sum(residual.^2);
    sampleCount = sampleCount + numel(residual);
end
rmseCombined = sqrt(sumSquaredError/sampleCount);
end
