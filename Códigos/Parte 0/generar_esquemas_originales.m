projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
figureDirectory = fullfile(projectRoot, 'Informe', 'figuras');
if ~isfolder(figureDirectory)
    mkdir(figureDirectory);
end

fig = figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 8 3.2]);
ax = axes(fig, 'Position', [0.02 0.05 0.96 0.9]);
hold(ax, 'on');
axis(ax, [0 1 0 1]);
axis(ax, 'off');
drawBox(ax, [0.04 0.43 0.23 0.3], 'MATLAB', [0.86 0.92 1]);
drawBox(ax, [0.385 0.43 0.23 0.3], 'Arduino', [0.9 0.95 0.88]);
drawBox(ax, [0.73 0.43 0.23 0.3], 'TCLab', [1 0.93 0.84]);
drawArrow(ax, [0.27 0.60], [0.385 0.60], 'u_1, D3');
drawArrow(ax, [0.385 0.48], [0.27 0.48], 'T_1, A0');
drawArrow(ax, [0.615 0.60], [0.73 0.60], 'Heater 1');
drawArrow(ax, [0.73 0.48], [0.615 0.48], 'Sensor 1');
text(ax, 0.5, 0.2, 'Heater 2 = 0%; Sensor 2 no utilizado', ...
    'HorizontalAlignment', 'center', 'FontSize', 10);
exportgraphics(fig, fullfile(figureDirectory, 'esquema_hardware.pdf'), ...
    'ContentType', 'vector');
close(fig);

fig = figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 7 3.4]);
ax = axes(fig, 'Position', [0.02 0.04 0.96 0.92]);
hold(ax, 'on');
axis(ax, [0 1 0 1]);
axis(ax, 'off');
drawBox(ax, [0.36 0.37 0.28 0.3], 'Nodo térmico T_1', [1 0.91 0.82]);
drawArrow(ax, [0.06 0.52], [0.36 0.52], 'Q_1(u)');
drawArrow(ax, [0.64 0.52], [0.94 0.52], 'q_{pérdida}');
text(ax, 0.5, 0.15, ...
    'C_1 dT_1/dt = \eta_1 u - h_1 A_1(T_1-T_a) - \epsilon_1\sigma A_1(T_1^4-T_a^4)', ...
    'HorizontalAlignment', 'center', 'FontSize', 9, 'Interpreter', 'tex');
text(ax, 0.5, 0.84, 'Ambiente: T_a', ...
    'HorizontalAlignment', 'center', 'FontSize', 10);
exportgraphics(fig, fullfile(figureDirectory, 'balance_energia_1estado.pdf'), ...
    'ContentType', 'vector');
close(fig);

fig = figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 8 4]);
ax = axes(fig, 'Position', [0.02 0.06 0.96 0.88]);
hold(ax, 'on');
axis(ax, [0 1 0 1]);
axis(ax, 'off');
drawBox(ax, [0.04 0.53 0.25 0.27], 'Transistor 1, T_1', [1 0.91 0.82]);
drawBox(ax, [0.375 0.53 0.25 0.27], 'Disipador, T_b', [0.88 0.92 0.96]);
drawBox(ax, [0.71 0.53 0.25 0.27], 'Transistor 2, T_2', [0.93 0.93 0.93]);
drawArrow(ax, [0.29 0.68], [0.375 0.68], 'G_{1b}');
drawArrow(ax, [0.625 0.68], [0.71 0.68], 'G_{2b}');
text(ax, 0.14, 0.39, 'Q_1(u_1)', 'HorizontalAlignment', 'center');
text(ax, 0.84, 0.39, 'u_2 = 0', 'HorizontalAlignment', 'center');
text(ax, 0.5, 0.2, ...
    'Cada nodo intercambia calor con T_a; T_2 no se mide en este montaje.', ...
    'HorizontalAlignment', 'center', 'FontSize', 9);
exportgraphics(fig, fullfile(figureDirectory, 'balance_energia_3estados.pdf'), ...
    'ContentType', 'vector');
close(fig);

function drawBox(ax, position, label, faceColor)
rectangle(ax, 'Position', position, 'Curvature', 0.08, ...
    'FaceColor', faceColor, 'EdgeColor', [0.2 0.2 0.2], 'LineWidth', 1.2);
text(ax, position(1) + position(3)/2, position(2) + position(4)/2, label, ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontSize', 10, 'Interpreter', 'tex');
end

function drawArrow(ax, startPoint, endPoint, label)
quiver(ax, startPoint(1), startPoint(2), ...
    endPoint(1) - startPoint(1), endPoint(2) - startPoint(2), ...
    0, 'Color', [0.15 0.15 0.15], 'LineWidth', 1.3, ...
    'MaxHeadSize', 0.22, 'AutoScale', 'off');
text(ax, (startPoint(1) + endPoint(1))/2, ...
    (startPoint(2) + endPoint(2))/2 + 0.06, label, ...
    'HorizontalAlignment', 'center', 'FontSize', 9, 'Interpreter', 'tex');
end
