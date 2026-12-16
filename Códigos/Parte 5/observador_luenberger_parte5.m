scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));
part4Path = fullfile(projectRoot, 'Códigos', 'Parte 4', ...
    'modelo_parte4.mat');
load(part4Path, 'model', 'controller');

Ad = model.Ad;
Bd = model.Bd;
C = model.Cd;
Ts = model.Ts_s;
uEq = model.uEq_pct;
Teq = model.Teq_C;
observerPoles = [0.94 0.97 0.99];
L = place(Ad', C', observerPoles)';
observerMatrix = Ad - L*C;
if rank(obsv(Ad, C)) ~= 3 || ...
        max(abs(eig(observerMatrix) - observerPoles(:))) > 1e-8
    error('TCLab:InvalidObserverDesign', ...
        'El modelo no es observable o los polos del observador no coinciden.');
end

tEnd = 600;
t = (0:Ts:tEnd)';
n = numel(t);
reference = zeros(n, 1);
reference(t >= 5 & t < 250) = 5;
reference(t >= 250) = 2;
uMin = controller.uMin_pct;
uMax = controller.uMax_pct;
initialEstimate = [0.2; -0.2; 0.3];

xFeedback = zeros(3, n);
xHatFeedback = repmat(initialEstimate, 1, n);
uFeedback = zeros(n, 1);
for k = 1:n - 1
    measuredOutput = C*xFeedback(:, k);
    uRaw = uEq + controller.Kff_pct_per_C*reference(k) - ...
        controller.Kfb_pct_per_C*xHatFeedback(:, k);
    uFeedback(k) = min(uMax, max(uMin, uRaw));
    deltaU = uFeedback(k) - uEq;
    xFeedback(:, k + 1) = Ad*xFeedback(:, k) + Bd*deltaU;
    innovation = measuredOutput - C*xHatFeedback(:, k);
    xHatFeedback(:, k + 1) = Ad*xHatFeedback(:, k) + ...
        Bd*deltaU + L*innovation;
end
uFeedback(n) = uFeedback(n - 1);

xIntegral = zeros(3, n);
xHatIntegral = repmat(initialEstimate, 1, n);
integralState = zeros(n, 1);
uIntegral = zeros(n, 1);
Kaug = controller.Kaug;
for k = 1:n - 1
    measuredOutput = C*xIntegral(:, k);
    trackingError = reference(k) - measuredOutput;
    uRaw = uEq - Kaug(1:3)*xHatIntegral(:, k) - ...
        Kaug(4)*integralState(k);
    uIntegral(k) = min(uMax, max(uMin, uRaw));
    saturated = abs(uIntegral(k) - uRaw) > 1e-10;
    if ~saturated || (uRaw > uMax && trackingError < 0) || ...
            (uRaw < uMin && trackingError > 0)
        integralState(k + 1) = integralState(k) + trackingError;
    else
        integralState(k + 1) = integralState(k);
    end
    deltaU = uIntegral(k) - uEq;
    xIntegral(:, k + 1) = Ad*xIntegral(:, k) + Bd*deltaU;
    innovation = measuredOutput - C*xHatIntegral(:, k);
    xHatIntegral(:, k + 1) = Ad*xHatIntegral(:, k) + ...
        Bd*deltaU + L*innovation;
end
uIntegral(n) = uIntegral(n - 1);

errorFeedback = xFeedback - xHatFeedback;
errorIntegral = xIntegral - xHatIntegral;
observer = struct('poles', observerPoles, 'L', L, ...
    'eigenvalues', eig(observerMatrix), ...
    'initialEstimate_C', initialEstimate, ...
    'measurementNoiseIncluded', false);
simulation = struct('t_s', t, 'referenceDeviation_C', reference, ...
    'stateFeedback_C', xFeedback, 'stateFeedbackEstimate_C', xHatFeedback, ...
    'stateFeedbackError_C', errorFeedback, ...
    'stateFeedbackU_pct', uFeedback, 'integral_C', xIntegral, ...
    'integralEstimate_C', xHatIntegral, ...
    'integralError_C', errorIntegral, 'integralU_pct', uIntegral);
save(fullfile(scriptDirectory, 'observador_parte5.mat'), ...
    'observer', 'simulation');

fprintf('Polos del observador: [%s]; rango de observabilidad = %d\n', ...
    num2str(eig(observerMatrix)', ' %.4f'), rank(obsv(Ad, C)));
fprintf(['Error de estimacion final (norma 2): realimentado = %.3g °C, ', ...
    'integral = %.3g °C\n'], ...
    norm(errorFeedback(:, end)), norm(errorIntegral(:, end)));
fprintf(['Control con observador (simulacion): u realimentado = [%.2f, %.2f] %%, ', ...
    'u integral = [%.2f, %.2f] %%\n'], ...
    min(uFeedback), max(uFeedback), min(uIntegral), max(uIntegral));
fprintf('El observador y los controladores no se han probado en hardware.\n');

fig = figure('Color', 'w');
tiledlayout(fig, 3, 2);
stateLabels = {'T_Q', 'T_S', 'T_{HS}'};
for stateIndex = 1:3
    nexttile;
    trueState_C = model.Ta_C + model.xEq_C(stateIndex) + ...
        xFeedback(stateIndex,:);
    estimatedState_C = model.Ta_C + model.xEq_C(stateIndex) + ...
        xHatFeedback(stateIndex,:);
    trueIntegralState_C = model.Ta_C + model.xEq_C(stateIndex) + ...
        xIntegral(stateIndex,:);
    estimatedIntegralState_C = model.Ta_C + model.xEq_C(stateIndex) + ...
        xHatIntegral(stateIndex,:);
    plot(t, trueState_C, 'b-', t, estimatedState_C, 'c--', ...
        t, trueIntegralState_C, 'r-', ...
        t, estimatedIntegralState_C, 'm--', 'LineWidth', 1.1);
    xlabel('Tiempo (s)');
    ylabel(sprintf('%s (°C)', stateLabels{stateIndex}));
    title(sprintf('Estado %s', stateLabels{stateIndex}));
    legend('Realimentación', 'Estimación', ...
        'Integral', 'Estimación integral', 'Location', 'best');
    grid on;
end
nexttile;
plot(t, errorFeedback', 'LineWidth', 1.0);
xlabel('Tiempo (s)');
ylabel('Error de estimacion (°C)');
legend('T_Q', 'T_S', 'T_{HS}', 'Location', 'best');
title('Error de estados: realimentación');
grid on;
nexttile;
plot(t, errorIntegral', 'LineWidth', 1.0);
xlabel('Tiempo (s)');
ylabel('Error de estimacion (°C)');
legend('T_Q', 'T_S', 'T_{HS}', 'Location', 'best');
title('Error de estados: acción integral');
grid on;
nexttile;
stairs(t, uFeedback, 'b-', 'LineWidth', 1.1);
hold on;
stairs(t, uIntegral, 'r-', 'LineWidth', 1.1);
xlabel('Tiempo (s)');
ylabel('u (%)');
legend('Realimentacion', 'Accion integral', 'Location', 'best');
title('Acciones de control');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte5_observador_control.pdf'), 'ContentType', 'vector');
