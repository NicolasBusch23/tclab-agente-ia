scriptDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDirectory));

if exist('a', 'var') ~= 1 || ~isa(a, 'arduino')
    error('TCLab:ArduinoNotConnected', ...
        ['No hay un objeto Arduino válido llamado a. Conecte el equipo en ', ...
         'COM5 con a = arduino(''COM5'', ''Uno'') y vuelva a ejecutar.']);
end

try
    voltageConnectionCheck_V = readVoltage(a, 'A0');
catch ME
    error('TCLab:ArduinoConnectionLost', ...
        ['No se pudo leer A0; no se enviaron comandos de salida. ', ...
         'Reconecte el Arduino y cree un objeto nuevo con ', ...
         'clear cleanupOutputs; clear a; a = arduino(''COM5'', ''Uno''). ', ...
         'Detalle: %s'], ...
        ME.message);
end
if ~isfinite(voltageConnectionCheck_V)
    error('TCLab:InvalidConnectionReading', ...
        'La lectura de conexión en A0 no es finita; no se enviaron comandos.');
end

setH1 = @(nivel) writePWMDutyCycle(a, 'D3', ...
    max(0, min(100, nivel))*0.9/100);
setH2 = @(nivel) writePWMDutyCycle(a, 'D5', ...
    max(0, min(100, nivel))*0.5/100);
setLed = @(nivel) writePWMDutyCycle(a, 'D9', max(0, min(1, nivel)));
cleanupOutputs = onCleanup(@() apagarCalentadores(a));
setH1(0);
setH2(0);
setLed(0);

modelFile = fullfile(projectRoot, 'Códigos', 'Parte 4', ...
    'modelo_parte4.mat');
observerFile = fullfile(scriptDirectory, 'observador_parte5.mat');
if ~isfile(modelFile) || ~isfile(observerFile)
    error('TCLab:MissingDiscreteDesign', ...
        'Ejecute primero los diseños de Parte 4 y Parte 5.');
end
design = load(modelFile, 'model', 'controller');
observerDesign = load(observerFile, 'observer');
model = design.model;
controller = design.controller;
observer = observerDesign.observer;

Ad = model.Ad;
Bd = model.Bd;
C = model.Cd;
Ts = model.Ts_s;
uEq = model.uEq_pct;
uMin = controller.uMin_pct;
uMax = controller.uMax_pct;
limiteTermico_C = 70;
preheatMax_s = 750;
controlDuration_s = 600;
stabilityWindow_s = 60;
stabilitySubwindow_s = 15;
stabilityWindowSamples = round(stabilityWindow_s/Ts) + 1;
stabilitySubwindowSamples = round(stabilitySubwindow_s/Ts);
stabilityBandHalfWidth_C = 1.0;
stabilitySlopeTolerance_C_per_s = 0.001;
TaTolerance_C = 0.5;
sampleOverrunTolerance_s = 0.2*Ts;

if ~isequal(size(Ad), [3 3]) || ~isequal(size(Bd), [3 1]) || ...
        ~isequal(size(C), [1 3]) || Ts <= 0 || ...
        ~isequal(size(observer.L), [3 1]) || ...
        ~isequal(size(controller.Kfb_pct_per_C), [1 3]) || ...
        ~isfinite(controller.Kff_pct_per_C) || ...
        uMin < 0 || uMax > 50 || uMin >= uMax || ...
        uEq < uMin || uEq > uMax
    error('TCLab:InvalidDiscreteDesign', ...
        'Las matrices discretas, el observador o el controlador no tienen dimensiones válidas.');
end

observerMatrix = Ad - observer.L*C;
if max(abs(sort(eig(observerMatrix)) - sort(observer.eigenvalues(:)))) > 1e-8
    error('TCLab:ObserverPoleMismatch', ...
        'Los polos del observador discreto no coinciden con el diseño guardado.');
end

T1Preflight_C = 100*readVoltage(a, 'A0');
marcaPreflight = datetime('now');
marcaPreflight.Format = 'yyyy-MM-dd''T''HH:mm:ss.SSS';
fprintf('Preflight: %s, T1 = %.2f °C, H1 = 0 %%, H2 = 0 %%.\n', ...
    char(marcaPreflight), T1Preflight_C);

if T1Preflight_C >= limiteTermico_C
    error('TCLab:ThermalLimitAtStart', ...
        'T1 = %.2f °C alcanza el límite de %.1f °C.', ...
        T1Preflight_C, limiteTermico_C);
end

confirmacionInicio = input(sprintf([ ...
    'T1 actual = %.2f °C. ¿Usarla como Ta e iniciar el ensayo? ', ...
    'Escriba SI para continuar: '], T1Preflight_C), 's');
if ~strcmpi(strtrim(confirmacionInicio), 'SI')
    fprintf('Ensayo cancelado; H1 = 0 %%, H2 = 0 %%.\n');
    clear cleanupOutputs;
    return;
end

T1Confirmacion_C = 100*readVoltage(a, 'A0');
fprintf('T1 revalidada antes de calentar = %.2f °C.\n', T1Confirmacion_C);
if abs(T1Confirmacion_C - T1Preflight_C) > TaTolerance_C
    error('TCLab:AmbientTemperatureChanged', ...
        ['T1 cambió %.2f °C desde la lectura confirmada. ', ...
         'No se aplicó potencia; repita el preflight.'], ...
        T1Confirmacion_C - T1Preflight_C);
end
if T1Confirmacion_C >= limiteTermico_C
    error('TCLab:ThermalLimitAtStart', ...
        'T1 = %.2f °C alcanza el límite de %.1f °C.', ...
        T1Confirmacion_C, limiteTermico_C);
end

Ta_C = T1Confirmacion_C;
xEq_C = model.xEq_C;
Teq_C = Ta_C + C*xEq_C;
referenceFcn = @(time_s) 5*(time_s >= 5 && time_s < 250) + ...
    2*(time_s >= 250);
maxSamples = floor((preheatMax_s + controlDuration_s)/Ts) + 2;
t_s = nan(maxSamples, 1);
T1_C = nan(maxSamples, 1);
u_pct = nan(maxSamples, 1);
phase = strings(maxSamples, 1);
simulationT1_C = nan(maxSamples, 1);
reference_C = nan(maxSamples, 1);
stateEstimate_C = nan(3, maxSamples);
sampleCount = 0;
thermalCutoff = false;
preheatClock = tic;

try
    setH1(uEq);
    setH2(0);
    t_s(1) = 0;
    T1_C(1) = T1Confirmacion_C;
    u_pct(1) = uEq;
    phase(1) = "precalentamiento";
    sampleCount = 1;
    fprintf('t = %7.2f s, T1 = %6.2f °C, u = %5.1f %% (precalentamiento)\n', ...
        t_s(1), T1_C(1), u_pct(1));

    maxPreheatSamples = floor(preheatMax_s/Ts) + 1;
    preheatComplete = false;
    for k = 2:maxPreheatSamples
        espera = (k - 1)*Ts - toc(preheatClock);
        if espera > 0
            pause(espera);
        end
        t_s(k) = toc(preheatClock);
        T1_C(k) = 100*readVoltage(a, 'A0');
        u_pct(k) = uEq;
        phase(k) = "precalentamiento";
        sampleCount = k;
        fprintf('t = %7.2f s, T1 = %6.2f °C, u = %5.1f %% (precalentamiento)\n', ...
            t_s(k), T1_C(k), u_pct(k));
        if T1_C(k) >= limiteTermico_C
            thermalCutoff = true;
            error('TCLab:ThermalLimitReached', ...
                'Se alcanzó T1 = %.2f °C durante el precalentamiento.', T1_C(k));
        end
        if sampleCount >= stabilityWindowSamples
            firstStabilitySample = sampleCount - stabilityWindowSamples + 1;
            stabilityMedians_C = zeros(4, 1);
            stabilityTimes_s = zeros(4, 1);
            for segment = 1:4
                firstSegmentSample = firstStabilitySample + ...
                    (segment - 1)*stabilitySubwindowSamples;
                segmentSamples = firstSegmentSample: ...
                    firstSegmentSample + stabilitySubwindowSamples;
                stabilityMedians_C(segment) = median(T1_C(segmentSamples));
                stabilityTimes_s(segment) = median(t_s(segmentSamples));
            end
            stabilityTrend = polyfit(stabilityTimes_s, stabilityMedians_C, 1);
            stabilityCenter_C = (max(stabilityMedians_C) + ...
                min(stabilityMedians_C))/2;
            stabilityHalfRange_C = (max(stabilityMedians_C) - ...
                min(stabilityMedians_C))/2;
            if stabilityHalfRange_C <= stabilityBandHalfWidth_C && ...
                    abs(stabilityTrend(1)) <= stabilitySlopeTolerance_C_per_s
                preheatComplete = true;
                fprintf(['T1 estable: centro=%.2f °C, semiancho=%.2f °C ', ...
                    '(tolerancia ±%.1f °C), pendiente=%.5f °C/s en %.0f s.\n'], ...
                    stabilityCenter_C, stabilityHalfRange_C, ...
                    stabilityBandHalfWidth_C, stabilityTrend(1), ...
                    stabilityWindow_s);
                break;
            end
        end
    end
    if ~preheatComplete
        error('TCLab:PreheatTimeout', ...
            ['T1 no cumplió el criterio de estabilidad en una ventana de ', ...
             '%.0f s antes del límite de %.0f s.'], ...
            stabilityWindow_s, preheatMax_s);
    end

    preheatEnd_s = t_s(sampleCount);
    nControl = floor(controlDuration_s/Ts) + 1;
    xHat = zeros(3, 1);
    xSimulation = zeros(3, 1);
    controlClock = tic;
    for k = 1:nControl
        espera = k*Ts - toc(controlClock);
        if espera > 0
            pause(espera);
        end
        controlTime_s = (k - 1)*Ts;
        actualTime_s = toc(controlClock);
        if abs(actualTime_s - k*Ts) > sampleOverrunTolerance_s
            error('TCLab:ControllerSampleOverrun', ...
                'El ciclo discreto excedió la tolerancia de %.3f s.', ...
                sampleOverrunTolerance_s);
        end
        globalTime_s = preheatEnd_s + actualTime_s;
        Tmeasured_C = 100*readVoltage(a, 'A0');
        yDeviation_C = Tmeasured_C - Teq_C;
        referenceDeviation_C = referenceFcn(controlTime_s);
        uRaw_pct = uEq + controller.Kff_pct_per_C* ...
            referenceDeviation_C - controller.Kfb_pct_per_C*xHat;
        uCommand_pct = min(uMax, max(uMin, uRaw_pct));
        setH1(uCommand_pct);
        setH2(0);

        sampleIndex = sampleCount + 1;
        sampleCount = sampleIndex;
        t_s(sampleIndex) = globalTime_s;
        T1_C(sampleIndex) = Tmeasured_C;
        u_pct(sampleIndex) = uCommand_pct;
        phase(sampleIndex) = "controlador_observador_discreto";
        reference_C(sampleIndex) = Teq_C + referenceDeviation_C;
        simulationT1_C(sampleIndex) = Teq_C + C*xSimulation;
        stateEstimate_C(:, sampleIndex) = xHat;
        fprintf('t = %7.2f s, T1 = %6.2f °C, u = %5.1f %%\n', ...
            globalTime_s, Tmeasured_C, uCommand_pct);

        if Tmeasured_C >= limiteTermico_C
            thermalCutoff = true;
            setH1(0);
            setH2(0);
            u_pct(sampleIndex) = 0;
            warning('TCLab:ThermalLimitReached', ...
                'Se alcanzó T1 = %.2f °C; ambos calentadores se apagaron.', ...
                Tmeasured_C);
            break;
        end
        if k < nControl
            deltaU_pct = uCommand_pct - uEq;
            innovation_C = yDeviation_C - C*xHat;
            xHat = Ad*xHat + Bd*deltaU_pct + observer.L*innovation_C;
            xSimulation = Ad*xSimulation + Bd*deltaU_pct;
        end
    end

    setH1(0);
    setH2(0);
    setLed(0);
catch ME
    apagarCalentadores(a);
    if sampleCount > 0
        datosParciales = struct('t_s', t_s(1:sampleCount), ...
            'T1_C', T1_C(1:sampleCount), 'u_pct', u_pct(1:sampleCount), ...
            'phase', phase(1:sampleCount), 'Ta_C', Ta_C, ...
            'Teq_C', Teq_C, 'Ts_s', Ts, ...
            'thermalCutoff', thermalCutoff, ...
            'estado', 'interrumpida_por_error', 'error', ME.message);
        marcaArchivo = datetime('now');
        marcaArchivo.Format = 'yyyyMMdd_HHmmss';
        save(fullfile(scriptDirectory, ...
            ['observador_parte5_parcial_' char(marcaArchivo) '.mat']), ...
            'datosParciales');
    end
    clear cleanupOutputs;
    rethrow(ME);
end

datosExperimento = struct('t_s', t_s(1:sampleCount), ...
    'T1_C', T1_C(1:sampleCount), 'u_pct', u_pct(1:sampleCount), ...
    'phase', phase(1:sampleCount), ...
    'simulationT1_C', simulationT1_C(1:sampleCount), ...
    'reference_C', reference_C(1:sampleCount), ...
    'stateEstimate_C', stateEstimate_C(:, 1:sampleCount), ...
    'Ta_C', Ta_C, 'Teq_C', Teq_C, 'Ts_s', Ts, ...
    'uEq_pct', uEq, 'uMin_pct', uMin, 'uMax_pct', uMax, ...
    'Ad', Ad, 'Bd', Bd, 'C', C, 'L', observer.L, ...
    'observerPoles', observer.eigenvalues, ...
    'controllerKfb', controller.Kfb_pct_per_C, ...
    'controllerKff', controller.Kff_pct_per_C, ...
    'thermalCutoff', thermalCutoff, ...
    'inicioMatlabDatetime', char(marcaPreflight));
marcaArchivo = datetime('now');
marcaArchivo.Format = 'yyyyMMdd_HHmmss';
nombreDatos = ['observador_parte5_experimental_' ...
    char(marcaArchivo) '.mat'];

controlIndices = phase(1:sampleCount) == "controlador_observador_discreto";
estimatedT1_C = Teq_C + C*stateEstimate_C(:, 1:sampleCount);
simulationError_C = T1_C(controlIndices) - ...
    simulationT1_C(controlIndices);
observerError_C = T1_C(controlIndices) - estimatedT1_C(controlIndices);
rmseSimulation_C = sqrt(mean(simulationError_C.^2));
rmseObserver_C = sqrt(mean(observerError_C.^2));
maeSimulation_C = mean(abs(simulationError_C));
maeObserver_C = mean(abs(observerError_C));
datosExperimento.estimatedT1_C = estimatedT1_C(1:sampleCount);
datosExperimento.rmseSimulation_C = rmseSimulation_C;
datosExperimento.rmseObserver_C = rmseObserver_C;
datosExperimento.maeSimulation_C = maeSimulation_C;
datosExperimento.maeObserver_C = maeObserver_C;
save(fullfile(scriptDirectory, nombreDatos), 'datosExperimento');

fig = figure('Color', 'w');
tiledlayout(fig, 2, 1);
nexttile;
plot(t_s(controlIndices), T1_C(controlIndices), 'b-', ...
    t_s(controlIndices), simulationT1_C(controlIndices), 'r--', ...
    t_s(controlIndices), estimatedT1_C(controlIndices), 'g-.', ...
    t_s(controlIndices), reference_C(controlIndices), 'k:', ...
    'LineWidth', 1.2);
yline(limiteTermico_C, '--m', 'Límite térmico');
ylabel('T_1 (°C)');
legend('Medición TCLab', 'Simulación discreta', ...
    'Salida estimada', 'Referencia', 'Location', 'best');
grid on;
nexttile;
stairs(t_s, u_pct, 'b-', 'LineWidth', 1.2);
ylabel('u (%)');
xlabel('Tiempo (s)');
grid on;
exportgraphics(fig, fullfile(projectRoot, 'Informe', 'figuras', ...
    ['observador_parte5_experimental_' char(marcaArchivo) '.pdf']), ...
    'ContentType', 'vector');

fprintf('Ensayo finalizado; H1 = 0 %%, H2 = 0 %%. Datos: %s\n', ...
    nombreDatos);
fprintf(['Comparación en la fase controlada: RMSE medición-simulación = %.3f °C, ', ...
    'RMSE medición-observador = %.3f °C; MAE = %.3f/%.3f °C.\n'], ...
    rmseSimulation_C, rmseObserver_C, maeSimulation_C, maeObserver_C);
clear cleanupOutputs;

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
