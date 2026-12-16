% Lectura de ambiente sin potencia por defecto.
% Confirmacion de usuario en chat requerida antes de definir
% autorizacionChatParte1 = true y volver a ejecutar este script.
% Ts = 1 s se usa para la adquisicion termica inicial; la discretizacion
% posterior a 0.35 s requiere validar primero el tiempo de ejecucion del ciclo.

if exist('autorizacionChatParte1', 'var') == 1 && ...
        islogical(autorizacionChatParte1) && isscalar(autorizacionChatParte1) && ...
        autorizacionChatParte1
    autorizada = true;
else
    autorizada = false;
end
autorizacionChatParte1 = false;

Ts = 1.0;
tiempoTotal = 300;
uTest = 20;
limiteTermico = 70;
toleranciaAmbiente = 0.5;

if exist('configParte1', 'var') == 1
    config = configParte1;
    clear configParte1;
    if ~isstruct(config) || ~isscalar(config) || ...
            ~all(isfield(config, {'uTest_pct', 'tiempoTotal_s'}))
        error('TCLab:InvalidPart1Configuration', ...
            'configParte1 debe incluir uTest_pct y tiempoTotal_s.');
    end
    if ~isnumeric(config.uTest_pct) || ~isscalar(config.uTest_pct) || ...
            ~isfinite(config.uTest_pct) || config.uTest_pct <= 0 || ...
            config.uTest_pct > 50 || ...
            ~isnumeric(config.tiempoTotal_s) || ...
            ~isscalar(config.tiempoTotal_s) || ...
            ~isfinite(config.tiempoTotal_s) || ...
            config.tiempoTotal_s <= Ts || config.tiempoTotal_s > 1800
        error('TCLab:InvalidPart1Configuration', ...
            'Use 0 < uTest_pct <= 50 y Ts < tiempoTotal_s <= 1800.');
    end
    uTest = config.uTest_pct;
    tiempoTotal = config.tiempoTotal_s;
end

if exist('a', 'var') ~= 1 || ~isa(a, 'arduino')
    a = arduino();
end
scriptDirectory = fileparts(mfilename('fullpath'));
h1 = @(nivel) writePWMDutyCycle(a, 'D3', max(0, min(100, nivel))*0.9/100);
h2 = @(nivel) writePWMDutyCycle(a, 'D5', max(0, min(100, nivel))*0.5/100);
led = @(nivel) writePWMDutyCycle(a, 'D9', max(0, min(1, nivel)));
apagado = onCleanup(@() apagarCalentadores(a));
h1(0);
h2(0);
led(0);

T1Actual = 100*mean(arrayfun(@(~) readVoltage(a, 'A0'), ones(10, 1)));

if ~autorizada
    Ta_parte1 = T1Actual;
    fprintf('t = %6.2f s, T1 = %6.2f °C, u = %3.0f %% (Ta)\n', ...
        0, T1Actual, 0);
    fprintf('Sin autorizacion de chat: no se aplico potencia (u = 0 %%).\n');
    clear apagado;
    clear h1 h2 led a;
    return;
end

if ~exist('Ta_parte1', 'var') || ~isnumeric(Ta_parte1) || ...
        ~isscalar(Ta_parte1) || ~isfinite(Ta_parte1)
    error('TCLab:MissingAmbientReference', ...
        'Falta la lectura Ta previa. Ejecute primero el modo de solo lectura y confirme Ta en el chat.');
end
if abs(T1Actual - Ta_parte1) > toleranciaAmbiente
    error('TCLab:AmbientTemperatureChanged', ...
        ['T1 cambió %.2f °C respecto a Ta. No se aplicó potencia; ', ...
         'vuelva a leer Ta y solicite una nueva confirmación.'], ...
        T1Actual - Ta_parte1);
end
if T1Actual >= limiteTermico
    error('TCLab:ThermalLimitAtStart', ...
        'T1 = %.2f °C alcanza el límite de %.1f °C; no se aplicó potencia.', ...
        T1Actual, limiteTermico);
end

fprintf('Inicio autorizado: Ts = %.2f s, u = %.1f %%, T1 límite = %.1f °C\n', ...
    Ts, uTest, limiteTermico);

nMax = floor(tiempoTotal/Ts) + 1;
t = nan(nMax, 1);
T1 = nan(nMax, 1);
u = zeros(nMax, 1);
t(1) = 0;
T1(1) = T1Actual;
fprintf('t = %6.2f s, T1 = %6.2f °C, u = %3.0f %%\n', t(1), T1(1), u(1));

marcaInicio = datetime('now');
marcaInicio.Format = 'yyyy-MM-dd''T''HH:mm:ss.SSS';
kFinal = 1;
corteTermico = false;
try
    h1(uTest);
    reloj = tic;
    for k = 2:nMax
        espera = (k - 1)*Ts - toc(reloj);
        if espera > 0
            pause(espera);
        end
        t(k) = toc(reloj);
        T1(k) = 100*readVoltage(a, 'A0');
        kFinal = k;
        if T1(k) >= limiteTermico
            h1(0);
            h2(0);
            u(k) = 0;
            corteTermico = true;
        else
            u(k) = uTest;
        end
        fprintf('t = %6.2f s, T1 = %6.2f °C, u = %3.0f %%\n', ...
            t(k), T1(k), u(k));
        if corteTermico
            warning('TCLab:ThermalLimitReached', ...
                'Se alcanzó %.2f °C; ambos calentadores se apagaron y la prueba se abortó.', T1(k));
            break;
        end
    end

    if ~corteTermico
        h1(0);
        h2(0);
        u(kFinal) = 0;
        fprintf('t = %6.2f s, T1 = %6.2f °C, u =   0 %% (fin de prueba)\n', ...
            t(kFinal), T1(kFinal));
    end
catch ME
    try
        readVoltage(a, 'A0');
    catch recoveryReadError
        warning('TCLab:RecoveryReadFailed', ...
            'No se pudo vaciar el búfer leyendo A0: %s', recoveryReadError.message);
    end
    apagarCalentadores(a);
    marcaFinIntento = datetime('now');
    marcaFinIntento.Format = 'yyyy-MM-dd''T''HH:mm:ss.SSS';
    datosAbortados = struct('t_s', t(1:kFinal), ...
        'T1_C', T1(1:kFinal), 'u_pct', u(1:kFinal), ...
        'Ta_C', Ta_parte1, 'Ts_s', Ts, 'uTest_pct', uTest, ...
        'limiteTermico_C', limiteTermico, 'corteTermico', false, ...
        'estado', 'interrumpida_por_error', 'error', ME.message, ...
        'inicioMatlabDatetime', char(marcaInicio), ...
        'finMatlabDatetime', char(marcaFinIntento));
    marcaArchivoAbortado = datetime('now');
    marcaArchivoAbortado.Format = 'yyyyMMdd_HHmmss';
    nombreArchivoAbortado = sprintf( ...
        'datos_parte1_abortado_u%g_pct_%s.mat', ...
        uTest, char(marcaArchivoAbortado));
    try
        save(fullfile(scriptDirectory, nombreArchivoAbortado), ...
            'datosAbortados');
        fprintf('Adquisición interrumpida; tramo parcial archivado en %s\n', ...
            nombreArchivoAbortado);
    catch archiveError
        warning('TCLab:PartialArchiveFailed', ...
            'No se pudo guardar el tramo parcial: %s', archiveError.message);
    end
    clear apagado;
    rethrow(ME);
end

marcaFin = datetime('now');
marcaFin.Format = 'yyyy-MM-dd''T''HH:mm:ss.SSS';
if kFinal < 8
    warning('TCLab:InsufficientDataForFit', ...
        'Se guardarán las muestras, pero no hay datos suficientes para ajustar el modelo.');
    modelo = struct('K_C_por_pct', NaN, 'tau_s', NaN, 'SSE', NaN);
else
    tiempoFit = t(2:kFinal);
    temperaturaFit = T1(2:kFinal);
    tiempoFit = tiempoFit - tiempoFit(1);
    K0 = max((max(temperaturaFit) - T1(1))/uTest, 1e-3);
    tau0 = max(tiempoFit(end)/3, Ts);
    costo = @(p) costoPrimerOrden(p, tiempoFit, temperaturaFit, T1(1), uTest);
    pFit = fminsearch(costo, log([K0 tau0]), ...
        optimset('Display', 'off', 'MaxIter', 1000, 'MaxFunEvals', 2000));
    modelo = struct('K_C_por_pct', exp(pFit(1)), ...
        'tau_s', exp(pFit(2)), 'SSE', costo(pFit));
    fprintf('Identificacion 1er orden: K = %.5g °C/%%, tau = %.3f s\n', ...
        modelo.K_C_por_pct, modelo.tau_s);
end

datos = struct('t_s', t(1:kFinal), 'T1_C', T1(1:kFinal), ...
    'u_pct', u(1:kFinal), 'Ta_C', Ta_parte1, 'Ts_s', Ts, ...
    'uTest_pct', uTest, 'limiteTermico_C', limiteTermico, ...
    'corteTermico', corteTermico, 'modelo', modelo, ...
    'inicioMatlabDatetime', char(marcaInicio), ...
    'finMatlabDatetime', char(marcaFin));
projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
save(fullfile(scriptDirectory, 'datos_parte1.mat'), 'datos');
marcaArchivo = datetime('now');
marcaArchivo.Format = 'yyyyMMdd_HHmmss';
nombreArchivoCorrida = sprintf('datos_parte1_u%g_pct_%s.mat', ...
    uTest, char(marcaArchivo));
save(fullfile(scriptDirectory, nombreArchivoCorrida), 'datos');
fprintf('Datos archivados en %s\n', nombreArchivoCorrida);

fig = figure('Color', 'w');
tiledlayout(fig, 2, 1);
nexttile;
plot(t(1:kFinal), T1(1:kFinal), 'b', 'LineWidth', 1.5);
yline(limiteTermico, '--r', 'Límite térmico');
ylabel('T_1 (°C)');
grid on;
nexttile;
stairs(t(1:kFinal), u(1:kFinal), 'r', 'LineWidth', 1.5);
xlabel('Tiempo (s)');
ylabel('u (%)');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    'respuesta_parte1.pdf'), 'ContentType', 'vector');
nombreFiguraCorrida = sprintf('respuesta_parte1_u%g_pct_%s.pdf', ...
    uTest, char(marcaArchivo));
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    nombreFiguraCorrida), 'ContentType', 'vector');

clear apagado;
clear h1 h2 led a;

function valor = costoPrimerOrden(p, t, temperatura, T0, entrada)
if any(~isfinite(p)) || any(abs(p) > 20)
    valor = realmax('double')/100;
    return;
end
K = exp(p(1));
tau = exp(p(2));
estimada = T0 + entrada*K*(1 - exp(-t/tau));
residuos = temperatura - estimada;
valor = sum(residuos.^2);
end

function apagarCalentadores(a)
try
    writePWMDutyCycle(a, 'D3', 0);
catch ME
    warning('TCLab:Heater1ShutdownFailed', ...
        'No se pudo confirmar Heater 1 apagado: %s', ME.message);
end
try
    writePWMDutyCycle(a, 'D5', 0);
catch ME
    warning('TCLab:Heater2ShutdownFailed', ...
        'No se pudo confirmar Heater 2 apagado: %s', ME.message);
end
try
    writePWMDutyCycle(a, 'D9', 0);
catch ME
    warning('TCLab:LEDShutdownFailed', ...
        'No se pudo confirmar LED apagado: %s', ME.message);
end
end
