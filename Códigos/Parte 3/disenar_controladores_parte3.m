scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));
load(fullfile(projectRoot, 'Códigos', 'Parte 2', ...
    'modelo_parte2.mat'), 'modelo');

Ts = modelo.Ts_s;
Ad = modelo.Ad;
Bd = modelo.Bd;
uEq = modelo.uEq_pct;
Teq = modelo.Teq_C;
uMin = 0;
uMax = 50;
tiempoTotal = 600;
t = (0:Ts:tiempoTotal)';
n = numel(t);

referencia = zeros(n, 1);
referencia(t >= 5 & t < 250) = 5;
referencia(t >= 250) = 2;

zFeedback = 0.995;
Kfb = (Ad - zFeedback)/Bd;
Kff = (1 - zFeedback)/Bd;
xFeedback = zeros(n, 1);
uFeedback = zeros(n, 1);
for k = 1:n - 1
    uRaw = uEq + Kff*referencia(k) - Kfb*xFeedback(k);
    uFeedback(k) = min(uMax, max(uMin, uRaw));
    deltaU = uFeedback(k) - uEq;
    xFeedback(k + 1) = Ad*xFeedback(k) + Bd*deltaU;
end
uFeedback(n) = uFeedback(n - 1);

zIntegral = [0.99 0.995];
Kx = (Ad + 1 - sum(zIntegral))/Bd;
Ki = (prod(zIntegral) - (Ad - Bd*Kx))/Bd;
Aaug = [Ad - Bd*Kx, Bd*Ki; -1, 1];
integratorState = zeros(n, 1);
xIntegral = zeros(n, 1);
uIntegral = zeros(n, 1);
for k = 1:n - 1
    error = referencia(k) - xIntegral(k);
    uRaw = uEq - Kx*xIntegral(k) + Ki*integratorState(k);
    uIntegral(k) = min(uMax, max(uMin, uRaw));
    saturated = abs(uIntegral(k) - uRaw) > 1e-10;
    if ~saturated || (uRaw > uMax && error < 0) || ...
            (uRaw < uMin && error > 0)
        integratorState(k + 1) = integratorState(k) + error;
    else
        integratorState(k + 1) = integratorState(k);
    end
    deltaU = uIntegral(k) - uEq;
    xIntegral(k + 1) = Ad*xIntegral(k) + Bd*deltaU;
end
uIntegral(n) = uIntegral(n - 1);

referenciaPequena = zeros(n, 1);
referenciaPequena(t >= 5 & t < 250) = 1;
referenciaPequena(t >= 250) = 0.5;
xFeedbackSmall = zeros(n, 1);
uFeedbackSmall = zeros(n, 1);
for k = 1:n - 1
    uRaw = uEq + Kff*referenciaPequena(k) - Kfb*xFeedbackSmall(k);
    uFeedbackSmall(k) = min(uMax, max(uMin, uRaw));
    deltaU = uFeedbackSmall(k) - uEq;
    xFeedbackSmall(k + 1) = Ad*xFeedbackSmall(k) + Bd*deltaU;
end
uFeedbackSmall(n) = uFeedbackSmall(n - 1);

integratorSmall = zeros(n, 1);
xIntegralSmall = zeros(n, 1);
uIntegralSmall = zeros(n, 1);
for k = 1:n - 1
    error = referenciaPequena(k) - xIntegralSmall(k);
    uRaw = uEq - Kx*xIntegralSmall(k) + Ki*integratorSmall(k);
    uIntegralSmall(k) = min(uMax, max(uMin, uRaw));
    saturated = abs(uIntegralSmall(k) - uRaw) > 1e-10;
    if ~saturated || (uRaw > uMax && error < 0) || ...
            (uRaw < uMin && error > 0)
        integratorSmall(k + 1) = integratorSmall(k) + error;
    else
        integratorSmall(k + 1) = integratorSmall(k);
    end
    deltaU = uIntegralSmall(k) - uEq;
    xIntegralSmall(k + 1) = Ad*xIntegralSmall(k) + Bd*deltaU;
end
uIntegralSmall(n) = uIntegralSmall(n - 1);

poleFeedback = Ad - Bd*Kfb;
poleIntegral = eig(Aaug);
controller = struct('Kfb_pct_per_C', Kfb, ...
    'Kff_pct_per_C', Kff, 'zFeedback', zFeedback, ...
    'Kx_pct_per_C', Kx, 'Ki_pct_per_C_sample', Ki, ...
    'zIntegral', zIntegral, 'poleFeedback', poleFeedback, ...
    'poleIntegral', poleIntegral, 'uMin_pct', uMin, 'uMax_pct', uMax);
simulacion = struct('t_s', t, 'referenceDeviation_C', referencia, ...
    'stateFeedback_C', xFeedback, 'stateFeedbackU_pct', uFeedback, ...
    'integralState_C', xIntegral, 'integralU_pct', uIntegral, ...
    'smallReferenceDeviation_C', referenciaPequena, ...
    'smallStateFeedback_C', xFeedbackSmall, ...
    'smallStateFeedbackU_pct', uFeedbackSmall, ...
    'smallIntegralState_C', xIntegralSmall, ...
    'smallIntegralU_pct', uIntegralSmall, ...
    'stateFeedbackT1_C', Teq + xFeedback, ...
    'integralT1_C', Teq + xIntegral, ...
    'absoluteReference_C', Teq + referencia);
save(fullfile(scriptDirectory, 'controladores_parte3.mat'), ...
    'controller', 'simulacion');

fprintf(['State feedback: Kfb = %.5f, Kff = %.5f, z = %.6f, ', ...
    'u range = [%.2f, %.2f] %%, final error = %.4f °C\n'], ...
    Kfb, Kff, poleFeedback, min(uFeedback), max(uFeedback), ...
    xFeedback(end) - referencia(end));
fprintf(['Integral: Kx = %.5f, Ki = %.5f, poles = %.6f, %.6f, ', ...
    'u range = [%.2f, %.2f] %%, final error = %.4f °C\n'], ...
    Kx, Ki, poleIntegral(1), poleIntegral(2), ...
    min(uIntegral), max(uIntegral), xIntegral(end) - referencia(end));

fig = figure('Color', 'w');
tiledlayout(fig, 2, 2);
nexttile;
plot(t, Teq + xFeedback, 'b-', t, Teq + referencia, 'b--', ...
    t, Teq + xFeedbackSmall, 'c-', ...
    t, Teq + referenciaPequena, 'c--', 'LineWidth', 1.2);
ylabel('T_1 (°C)');
title('Realimentación de estados con prealimentación');
legend('Grande: T_1', 'Grande: referencia', ...
    'Pequeña: T_1', 'Pequeña: referencia', 'Location', 'southeast');
grid on;
nexttile;
stairs(t, uFeedback, 'b-', 'LineWidth', 1.2);
hold on;
stairs(t, uFeedbackSmall, 'c-', 'LineWidth', 1.2);
ylabel('u (%)');
legend('Señal grande', 'Señal pequeña', 'Location', 'best');
grid on;
nexttile;
plot(t, Teq + xIntegral, 'r-', t, Teq + referencia, 'r--', ...
    t, Teq + xIntegralSmall, 'm-', ...
    t, Teq + referenciaPequena, 'm--', 'LineWidth', 1.2);
xlabel('Tiempo (s)');
ylabel('T_1 (°C)');
title('Control con acción integral');
legend('Grande: T_1', 'Grande: referencia', ...
    'Pequeña: T_1', 'Pequeña: referencia', 'Location', 'southeast');
grid on;
nexttile;
stairs(t, uIntegral, 'r-', 'LineWidth', 1.2);
hold on;
stairs(t, uIntegralSmall, 'm-', 'LineWidth', 1.2);
xlabel('Tiempo (s)');
ylabel('u (%)');
legend('Señal grande', 'Señal pequeña', 'Location', 'best');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte3_controladores.pdf'), 'ContentType', 'vector');
