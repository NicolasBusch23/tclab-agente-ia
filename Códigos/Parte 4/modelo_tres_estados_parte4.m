scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));
part1Path = fullfile(projectRoot, 'Códigos', 'Parte 1', ...
    'datos_parte1_u15_pct_20261216_035549.mat');
load(part1Path, 'datos');

parameters = struct( ...
    'mQ_kg', 1.9517e-3, ...
    'mS_kg', 2.3e-4, ...
    'mH_kg', 6e-3, ...
    'cp_J_per_kgK', 1900, ...
    'CH_J_per_kgK', 880, ...
    'KQHS_W_per_K', 1/35.7, ...
    'KQS_W_per_K', 1/56.55, ...
    'KQA_W_per_K', 1/62.5, ...
    'KSA_W_per_K', 1/180, ...
    'KAHS_W_per_K', 1/14, ...
    'Ku_W_per_pct', 0.053, ...
    'source', 'Guia de Informe TCLab, tabla de parametros de Parte 4');

CQ = parameters.cp_J_per_kgK*parameters.mQ_kg;
CS = parameters.cp_J_per_kgK*parameters.mS_kg;
CH = parameters.CH_J_per_kgK*parameters.mH_kg;
KQHS = parameters.KQHS_W_per_K;
KQS = parameters.KQS_W_per_K;
KQA = parameters.KQA_W_per_K;
KSA = parameters.KSA_W_per_K;
KAHS = parameters.KAHS_W_per_K;
Ku = parameters.Ku_W_per_pct;

A = [-(KQHS + KQS + KQA)/CQ, KQS/CQ, KQHS/CQ; ...
    KQS/CS, -(KQS + KSA)/CS, 0; ...
    KQHS/CH, 0, -(KQHS + KAHS)/CH];
B = [Ku/CQ; 0; 0];
C = [0 1 0];
D = 0;

Ts = 1.0;
Ad = expm(A*Ts);
Bd = A\((Ad - eye(3))*B);
Cd = C;
Dd = D;
eigenvaluesContinuous = eig(A);
eigenvaluesDiscrete = eig(Ad);
controllabilityRank = rank(ctrb(Ad, Bd));
observabilityRank = rank(obsv(Ad, Cd));
if controllabilityRank ~= 3 || observabilityRank ~= 3 || ...
        any(real(eigenvaluesContinuous) >= 0)
    error('TCLab:InvalidThreeStateModel', ...
        'El modelo nominal no cumple estabilidad y rangos estructurales completos.');
end

Ta = datos.Ta_C;
uEq = datos.uTest_pct;
xEq = -A\(B*uEq);
Teq = Ta + C*xEq;

nMeasured = numel(datos.t_s);
xMeasuredModel = zeros(3, nMeasured);
for k = 1:nMeasured - 1
    deltaTime = datos.t_s(k + 1) - datos.t_s(k);
    if ~isfinite(deltaTime) || deltaTime <= 0
        error('TCLab:InvalidMeasurementTime', ...
            'Los tiempos de la adquisicion deben ser estrictamente crecientes.');
    end
    AdMeasured = expm(A*deltaTime);
    BdMeasured = A\((AdMeasured - eye(3))*B);
    xMeasuredModel(:, k + 1) = AdMeasured*xMeasuredModel(:, k) + ...
        BdMeasured*datos.u_pct(k);
end
predictedT1 = Ta + (C*xMeasuredModel)';
residualMeasured = predictedT1 - datos.T1_C;
comparison = struct('t_s', datos.t_s, ...
    'measuredT1_C', datos.T1_C, 'predictedT1_C', predictedT1, ...
    'rmse_C', sqrt(mean(residualMeasured.^2)), ...
    'mae_C', mean(abs(residualMeasured)), ...
    'maximumAbsoluteError_C', max(abs(residualMeasured)), ...
    'parametersAdjusted', false);

uMin = 0;
uMax = 50;
tEnd = 600;
t = (0:Ts:tEnd)';
n = numel(t);
reference = zeros(n, 1);
reference(t >= 5 & t < 250) = 5;
reference(t >= 250) = 2;

feedbackPoles = [0.96 0.97 0.98];
Kfb = place(Ad, Bd, feedbackPoles);
Kff = 1/(C*((eye(3) - (Ad - Bd*Kfb))\Bd));
xFeedback = zeros(3, n);
uFeedback = zeros(n, 1);
for k = 1:n - 1
    uRaw = uEq + Kff*reference(k) - Kfb*xFeedback(:, k);
    uFeedback(k) = min(uMax, max(uMin, uRaw));
    xFeedback(:, k + 1) = Ad*xFeedback(:, k) + ...
        Bd*(uFeedback(k) - uEq);
end
uFeedback(n) = uFeedback(n - 1);

integralPoles = [0.95 0.96 0.97 0.98];
Aaug = [Ad zeros(3, 1); -C 1];
Baug = [Bd; 0];
if rank(ctrb(Aaug, Baug)) ~= 4
    error('TCLab:IntegralAugmentationNotControllable', ...
        'La planta aumentada con el integrador no es controlable.');
end
Kaug = place(Aaug, Baug, integralPoles);
xIntegral = zeros(3, n);
integralState = zeros(n, 1);
uIntegral = zeros(n, 1);
for k = 1:n - 1
    trackingError = reference(k) - C*xIntegral(:, k);
    uRaw = uEq - Kaug(1:3)*xIntegral(:, k) - ...
        Kaug(4)*integralState(k);
    uIntegral(k) = min(uMax, max(uMin, uRaw));
    saturated = abs(uIntegral(k) - uRaw) > 1e-10;
    if ~saturated || (uRaw > uMax && trackingError < 0) || ...
            (uRaw < uMin && trackingError > 0)
        integralState(k + 1) = integralState(k) + trackingError;
    else
        integralState(k + 1) = integralState(k);
    end
    xIntegral(:, k + 1) = Ad*xIntegral(:, k) + ...
        Bd*(uIntegral(k) - uEq);
end
uIntegral(n) = uIntegral(n - 1);

smallReference = zeros(n, 1);
smallReference(t >= 5 & t < 250) = 1;
smallReference(t >= 250) = 0.5;
xFeedbackSmall = zeros(3, n);
uFeedbackSmall = zeros(n, 1);
for k = 1:n - 1
    uRaw = uEq + Kff*smallReference(k) - Kfb*xFeedbackSmall(:, k);
    uFeedbackSmall(k) = min(uMax, max(uMin, uRaw));
    xFeedbackSmall(:, k + 1) = Ad*xFeedbackSmall(:, k) + ...
        Bd*(uFeedbackSmall(k) - uEq);
end
uFeedbackSmall(n) = uFeedbackSmall(n - 1);

xIntegralSmall = zeros(3, n);
integralStateSmall = zeros(n, 1);
uIntegralSmall = zeros(n, 1);
for k = 1:n - 1
    trackingError = smallReference(k) - C*xIntegralSmall(:, k);
    uRaw = uEq - Kaug(1:3)*xIntegralSmall(:, k) - ...
        Kaug(4)*integralStateSmall(k);
    uIntegralSmall(k) = min(uMax, max(uMin, uRaw));
    saturated = abs(uIntegralSmall(k) - uRaw) > 1e-10;
    if ~saturated || (uRaw > uMax && trackingError < 0) || ...
            (uRaw < uMin && trackingError > 0)
        integralStateSmall(k + 1) = integralStateSmall(k) + trackingError;
    else
        integralStateSmall(k + 1) = integralStateSmall(k);
    end
    xIntegralSmall(:, k + 1) = Ad*xIntegralSmall(:, k) + ...
        Bd*(uIntegralSmall(k) - uEq);
end
uIntegralSmall(n) = uIntegralSmall(n - 1);

controller = struct('feedbackPoles', feedbackPoles, ...
    'Kfb_pct_per_C', Kfb, 'Kff_pct_per_C', Kff, ...
    'integralPoles', integralPoles, 'Kaug', Kaug, ...
    'uMin_pct', uMin, 'uMax_pct', uMax);
model = struct('parameters', parameters, 'A', A, 'B', B, ...
    'C', C, 'D', D, 'Ad', Ad, 'Bd', Bd, 'Cd', Cd, 'Dd', Dd, ...
    'Ts_s', Ts, 'Ta_C', Ta, 'uEq_pct', uEq, 'xEq_C', xEq, ...
    'Teq_C', Teq, 'eigenvaluesContinuous', eigenvaluesContinuous, ...
    'eigenvaluesDiscrete', eigenvaluesDiscrete, ...
    'controllabilityRank', controllabilityRank, ...
    'observabilityRank', observabilityRank);
simulation = struct('t_s', t, 'referenceDeviation_C', reference, ...
    'stateFeedback_C', xFeedback, 'stateFeedbackU_pct', uFeedback, ...
    'integral_C', xIntegral, 'integralState', integralState, ...
    'integralU_pct', uIntegral, ...
    'smallReferenceDeviation_C', smallReference, ...
    'smallStateFeedback_C', xFeedbackSmall, ...
    'smallStateFeedbackU_pct', uFeedbackSmall, ...
    'smallIntegral_C', xIntegralSmall, ...
    'smallIntegralState', integralStateSmall, ...
    'smallIntegralU_pct', uIntegralSmall);
save(fullfile(scriptDirectory, 'modelo_parte4.mat'), ...
    'model', 'controller', 'simulation', 'comparison');

fprintf(['Modelo nominal 3 estados: rangos ctrb/obsv = %d/%d; ', ...
    'polos continuos = [%s]\n'], controllabilityRank, ...
    observabilityRank, num2str(eigenvaluesContinuous', ' %.5f'));
fprintf(['Comparacion sin ajuste con unica corrida P1: RMSE = %.3f °C, ', ...
    'MAE = %.3f °C, error maximo = %.3f °C\n'], ...
    comparison.rmse_C, comparison.mae_C, ...
    comparison.maximumAbsoluteError_C);
fprintf(['Equilibrio nominal a u = %.1f %%: T1 = %.2f °C; ', ...
    'control realimentado u = [%.2f, %.2f] %%; integral u = [%.2f, %.2f] %%\n'], ...
    uEq, Teq, min(uFeedback), max(uFeedback), ...
    min(uIntegral), max(uIntegral));
fprintf(['Prueba de señal pequeña (1 y 0.5 °C): u realimentado = ', ...
    '[%.2f, %.2f] %%; integral = [%.2f, %.2f] %%\n'], ...
    min(uFeedbackSmall), max(uFeedbackSmall), ...
    min(uIntegralSmall), max(uIntegralSmall));
fprintf('Los parametros de la guia no se ajustaron a los datos disponibles.\n');

fig = figure('Color', 'w');
tiledlayout(fig, 3, 1);
nexttile;
plot(datos.t_s, datos.T1_C, 'k-', 'LineWidth', 1.2);
hold on;
plot(datos.t_s, predictedT1, 'r--', 'LineWidth', 1.2);
ylabel('T_1 (°C)');
title('Validacion del modelo nominal de tres estados');
legend('Medicion P1', 'Modelo nominal', 'Location', 'southeast');
grid on;
nexttile;
plot(t, Teq + (C*xFeedback)', 'b-', ...
    t, Teq + (C*xIntegral)', 'r-', ...
    t, Teq + reference, 'k--', 'LineWidth', 1.2);
ylabel('T_1 (°C)');
legend('Realimentacion de estados', 'Accion integral', ...
    'Referencia', 'Location', 'southeast');
grid on;
nexttile;
stairs(t, uFeedback, 'b-', 'LineWidth', 1.1);
hold on;
stairs(t, uIntegral, 'r-', 'LineWidth', 1.1);
ylabel('u (%)');
xlabel('Tiempo (s)');
legend('Realimentacion de estados', 'Accion integral', ...
    'Location', 'southeast');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte4_modelo_control.pdf'), 'ContentType', 'vector');

smallFig = figure('Color', 'w');
tiledlayout(smallFig, 2, 1);
nexttile;
plot(t, Teq + C*xFeedbackSmall, 'b-', ...
    t, Teq + C*xIntegralSmall, 'r-', ...
    t, Teq + smallReference, 'k--', 'LineWidth', 1.2);
ylabel('T_1 (°C)');
title('Seguimiento de señal pequeña');
legend('Realimentación', 'Acción integral', 'Referencia', ...
    'Location', 'southeast');
grid on;
nexttile;
stairs(t, uFeedbackSmall, 'b-', 'LineWidth', 1.1);
hold on;
stairs(t, uIntegralSmall, 'r-', 'LineWidth', 1.1);
xlabel('Tiempo (s)');
ylabel('u (%)');
legend('Realimentación', 'Acción integral', 'Location', 'best');
grid on;
exportgraphics(smallFig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte4_senal_pequena.pdf'), 'ContentType', 'vector');
