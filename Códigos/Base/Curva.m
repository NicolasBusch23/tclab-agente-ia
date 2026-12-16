% Curva de reaccion TCLab - un solo heater
clear; clc; close all;

% Inicializar TCLab
tclab;

% Ajustes de tiempo
Ts = 1;              % tiempo de muestreo [s]
tiempo_total = 15;   % duracion total [s]
n = round(tiempo_total / Ts) + 1;

% Variables
t = zeros(n,1);
T1 = zeros(n,1);
Q1 = zeros(n,1);
T2 = zeros(n,1);
Q2 = zeros(n,1);

% Escalon aplicado
u1 = 20;             % potencia del heater 1 en %
u2 = 20;             % potencia del heater 2 en %
t_escalon = 0;       % instante del escalon [s]

disp('Iniciando prueba...')

for k = 1:n
    t(k) = (k-1)*Ts;
    
    if t(k) >= t_escalon
        ht1 = u1;
        ht2 = u2;
    else
        ht1 = 0;
        ht2 = 0;
    end
    
    Q1(k) = ht1;
    Q2(k) = ht2;

    % Aplicar potencia
    h1(ht1);
    h2(ht2);
    
    % Leer temperatura
    T1(k) = T1C();
    T2(k) = T2C();
    
    % Mostrar en consola
    fprintf('t = %6.2f s, Q1 = %3.0f %%, T1 = %6.2f °C, Q2 = %3.0f %%, T2 = %6.2f °C\n', t(k), Q1(k), T1(k), Q2(k), T2(k));
    
    % LED
    % brightness1 = (T1(k) - 30)/50.0;
    % brightness = max(0,min(1,brightness1));
    % led(brightness);
    
    pause(Ts);
end

% Apagar heaters al finalizar
h1(0);
h2(0);
led(0);

%% ===== Graficas =====
figure;

subplot(4,1,1)
plot(t,Q1,'r','LineWidth',1.5)
ylabel('Q1 (%)')
grid on
title('Entrada escalon - Heater 1')

subplot(4,1,2)
plot(t,T1,'b','LineWidth',1.5)
xlabel('Tiempo (s)')
ylabel('T1 (°C)')
grid on
title('Curva de reaccion - Temperatura T1')

subplot(4,2,1)
plot(t,Q2,'r','LineWidth',1.5)
ylabel('Q2 (%)')
grid on
title('Entrada escalon - Heater 2')

subplot(4,2,2)
plot(t,T2,'b','LineWidth',1.5)
xlabel('Tiempo (s)')
ylabel('T2 (°C)')
grid on
title('Curva de reaccion - Temperatura T2')


