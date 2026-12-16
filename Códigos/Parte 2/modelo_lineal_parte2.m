scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));
part1DataPath = fullfile(projectRoot, 'Códigos', 'Parte 1', ...
    'datos_parte1_u15_pct_20261216_035549.mat');
load(part1DataPath, 'datos');

if ~isfield(datos, 'modelo') || ...
        ~isfield(datos.modelo, 'K_C_por_pct') || ...
        ~isfield(datos.modelo, 'tau_s') || ...
        ~isfield(datos, 'Ta_C')
    error('TCLab:MissingPart1Model', ...
        'Se requieren los resultados de identificación de la Parte 1.');
end

K = datos.modelo.K_C_por_pct;
tau = datos.modelo.tau_s;
Ta = datos.Ta_C;
uEq = datos.uTest_pct;
Ts = 0.35;

if ~isfinite(K) || ~isfinite(tau) || tau <= 0 || ~isfinite(Ta)
    error('TCLab:InvalidPart1Model', ...
        'Los parámetros identificados no son válidos para la linealización.');
end

Teq = Ta + K*uEq;
Ac = -1/tau;
Bc = K/tau;
Cc = 1;
Dc = 0;
Ad = exp(Ac*Ts);
Bd = K*(1 - Ad);
Cd = Cc;
Dd = Dc;

controllabilityMatrix = Bc;
observabilityMatrix = Cc;
controllabilityRank = rank(controllabilityMatrix);
observabilityRank = rank(observabilityMatrix);
isDiscreteStable = abs(Ad) < 1;

deltaU = 5;
tEnd = ceil(5*tau/Ts)*Ts;
t = (0:Ts:tEnd)';
xContinuous = K*deltaU*(1 - exp(-t/tau));
xDiscrete = zeros(size(t));
for k = 1:numel(t) - 1
    xDiscrete(k + 1) = Ad*xDiscrete(k) + Bd*deltaU;
end

modelo = struct('K_C_por_pct', K, 'tau_s', tau, 'Ta_C', Ta, ...
    'uEq_pct', uEq, 'Teq_C', Teq, 'Ts_s', Ts, ...
    'Ac', Ac, 'Bc', Bc, 'Cc', Cc, 'Dc', Dc, ...
    'Ad', Ad, 'Bd', Bd, 'Cd', Cd, 'Dd', Dd, ...
    'controllabilityRank', controllabilityRank, ...
    'observabilityRank', observabilityRank, ...
    'isDiscreteStable', isDiscreteStable, ...
    'continuousCycleTimeVerified', false);
simulacion = struct('t_s', t, 'deltaU_pct', deltaU, ...
    'deltaTContinuous_C', xContinuous, 'deltaTDiscrete_C', xDiscrete);
save(fullfile(scriptDirectory, 'modelo_parte2.mat'), 'modelo', 'simulacion');

fprintf(['Punto de operación: u_eq = %.2f %%, T_eq = %.2f °C\n', ...
    'Continuo: Ac = %.8g, Bc = %.8g, Cc = %.1f, Dc = %.1f\n', ...
    'Ts = %.2f s; discreto ZOH: Ad = %.10f, Bd = %.10f\n', ...
    'rangos: controlabilidad = %d, observabilidad = %d; estable = %d\n', ...
    'Tiempo de ciclo físico a Ts=%.2f s verificado: no\n'], ...
    uEq, Teq, Ac, Bc, Cc, Dc, Ts, Ad, Bd, ...
    controllabilityRank, observabilityRank, isDiscreteStable, Ts);

fig = figure('Color', 'w');
tiledlayout(fig, 2, 1);
nexttile;
plot(t, xContinuous, 'b-', 'LineWidth', 1.5);
hold on;
plot(t, xDiscrete, 'r--', 'LineWidth', 1.2);
ylabel('\Delta T_1 (°C)');
legend('Continuo', 'Discreto ZOH', 'Location', 'southeast');
grid on;
title('Validación numérica de la discretización exacta');
nexttile;
stairs(t, deltaU*ones(size(t)), 'k', 'LineWidth', 1.2);
xlabel('Tiempo (s)');
ylabel('\Delta u (%)');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'parte2_zoh.pdf'), 'ContentType', 'vector');
