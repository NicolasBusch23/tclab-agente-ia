scriptDirectory = fileparts(mfilename('fullpath'));
load(fullfile(scriptDirectory, ...
    'datos_parte1_u10_pct_20261216_062131.mat'), 'datos');

if ~isfield(datos, 'modelo') || ...
        ~isfield(datos.modelo, 'K_C_por_pct') || ...
        ~isfield(datos.modelo, 'tau_s') || ...
        ~isfield(datos, 'Ta_C')
    error('TCLab:MissingIdentifiedModel', ...
        'El archivo de datos no contiene el modelo preliminar y Ta requeridos.');
end

K = datos.modelo.K_C_por_pct;
tau = datos.modelo.tau_s;
Ta = datos.Ta_C;
uStep = 15;
TsSimulation = 1;

if ~isfinite(K) || ~isfinite(tau) || tau <= 0 || ~isfinite(Ta)
    error('TCLab:InvalidIdentifiedModel', ...
        'Los parámetros del modelo preliminar no son válidos para simular.');
end

tFiveTau = 5*tau;
tEnd = ceil(tFiveTau/TsSimulation)*TsSimulation;
t = (0:TsSimulation:tEnd)';
T1 = Ta + K*uStep*(1 - exp(-t/tau));
u = uStep*ones(size(t));
T1AtFiveTau = interp1(t, T1, tFiveTau);
T1SteadyState = Ta + K*uStep;
fractionAtFiveTau = (T1AtFiveTau - Ta)/(T1SteadyState - Ta);

simulacion = struct('t_s', t, 'T1_C', T1, 'u_pct', u, ...
    'Ta_C', Ta, 'K_C_por_pct', K, 'tau_s', tau, ...
    'uStep_pct', uStep, 'T1AtFiveTau_C', T1AtFiveTau, ...
    'T1SteadyState_C', T1SteadyState, ...
    'fractionAtFiveTau', fractionAtFiveTau, ...
    'tFiveTau_s', tFiveTau);
save(fullfile(scriptDirectory, 'simulacion_parte1_15pct.mat'), 'simulacion');

fprintf(['Modelo preliminar: K = %.5f °C/%%, tau = %.3f s, Ta = %.2f °C\n', ...
    'u = %.1f %%: T1(5 tau) = %.2f °C (%.1f %% del cambio final); ', ...
    'T1_ss = %.2f °C; 5 tau = %.1f s\n'], ...
    K, tau, Ta, uStep, T1AtFiveTau, ...
    100*fractionAtFiveTau, T1SteadyState, tFiveTau);

fig = figure('Color', 'w');
tiledlayout(fig, 2, 1);
nexttile;
plot(t, T1, 'b', 'LineWidth', 1.5);
hold on;
yline(T1SteadyState, '--r', 'Asintota del modelo');
xline(tFiveTau, '--k', '5 tau');
plot(tFiveTau, T1AtFiveTau, 'ko', 'MarkerFaceColor', 'k');
ylabel('T_1 (°C)');
grid on;
title('Simulación del modelo preliminar ante un escalón de 15 %');
nexttile;
stairs(t, u, 'r', 'LineWidth', 1.5);
xlabel('Tiempo (s)');
ylabel('u (%)');
grid on;

exportgraphics(fig, fullfile(scriptDirectory, ...
    'simulacion_referencia_15pct.pdf'), 'ContentType', 'vector');
