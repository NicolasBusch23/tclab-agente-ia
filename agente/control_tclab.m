function varargout = control_tclab(etapa, varargin)
%CONTROL_TCLAB Control del TCLab con el modelo de 3 estados. Todo en un archivo.
%   control_tclab("pruebas")                   seguridad, sin hardware
%   control_tclab("hardware", puerto)          enlace y sensor, con u = 0
%   control_tclab("identificar")               ajusta 5 parametros
%   control_tclab("excitar", modo, puerto)     escalones de u para validar
%   control_tclab("disenar")                   analisis, observador y 2 controladores
%   control_tclab("robustez")                  ambos controladores, simulados
%   control_tclab("ensayo", ctrl, modo, puerto, escenario)
%        ctrl: "ff" (prealimentado) | "int" (accion integral)
%        escenario: "protocolo" | "ventilador" | "ventilador70" (u hasta 70 %) | "soplo"
%   control_tclab("resultados")                metricas y figuras (PDF) de lo medido
%   Detener un ensayo: crear un archivo PARAR en la raiz del proyecto.
switch string(etapa)
    case "pruebas",     pruebas();
    case "hardware",    hardware(varargin{:});
    case "identificar", [varargout{1:nargout}] = identificar();
    case "excitar",     [varargout{1:nargout}] = excitar(varargin{:});
    case "disenar",     [varargout{1:nargout}] = disenar();
    case "robustez",    robustez();
    case "ensayo",      [varargout{1:nargout}] = ensayo(varargin{:});
    case "resultados",  resultados(); figurasInforme(); rafagas();
    otherwise, error('tclab:etapa','Etapa desconocida: %s',etapa);
end
end

%% ===== 1. Configuracion y modelo =====
function c = config()
c.raiz = fileparts(fileparts(mfilename('fullpath')));
c.datos = fullfile(c.raiz,'agente','datos');
c.figuras = fullfile(c.raiz,'agente','figuras');
c.paro = fullfile(c.raiz,'PARAR');
c.Ts = 1;                     % [s]
c.uEq = 20;                   % [%] punto de operacion
c.Tcorte = 70;                % [C] apaga y aborta
c.Tmin = 10;                  % [C] menos: sensor suelto
c.salto = 10;                 % [C] maximo entre muestras
c.energiaSinRespuesta = 3000; % [% s] sin que T1 suba 2 C
c.retrasoMax = 5;             % [s]
if ~isfolder(c.datos), mkdir(c.datos); end
if ~isfolder(c.figuras), mkdir(c.figuras); end
end

function p = nominal()         % tabla de la Parte 4 de la guia
p = struct('mQ',1.9517e-3,'mS',2.3e-4,'mH',6e-3,'Cp',1900,'CH',880, ...
    'KQHS',1/35.7,'KQS',1/56.55,'KQA',1/62.5,'KAS',1/180,'KAHS',1/14,'Ku',0.053);
end

function m = modelo(p, Ts)     % x = [TQ;TS;TH] - Ta,  y = TS - Ta
CQ = p.Cp*p.mQ;  CS = p.Cp*p.mS;  CH = p.CH*p.mH;
m.A = [-(p.KQHS+p.KQS+p.KQA)/CQ, p.KQS/CQ, p.KQHS/CQ
        p.KQS/CS, -(p.KQS+p.KAS)/CS, 0
        p.KQHS/CH, 0, -(p.KQHS+p.KAHS)/CH];
m.B = [p.Ku/CQ;0;0];  m.C = [0 1 0];
M = expm([m.A m.B;zeros(1,4)]*Ts);            % ZOH exacto
m.Ad = M(1:3,1:3);  m.Bd = M(1:3,4);  m.p = p;  m.Ts = Ts;
end

function m = modeloAjustado()
c = config();  s = load(fullfile(c.datos,'modelo.mat'));
m = modelo(s.p, c.Ts);
end

%% ===== 2. Lazo de ensayo con seguridad =====
function r = correr(planta, nombre, ley, durMax)
% ley(t,T1) -> [u, info], info = struct(ref,xh(3x1),fase,fin)
c = config();
if isfile(c.paro), error('tclab:paro','Existe PARAR; borrelo para iniciar.'); end
ini = datetime('now');
base = fullfile(c.datos,sprintf('%s_%s_%s',nombre,planta.modo, ...
    char(ini,'yyyyMMdd_HHmmss_SSS')));
r = struct('nombre',char(nombre),'modo',char(planta.modo),'Ts',c.Ts, ...
    'inicio',char(ini,'yyyy-MM-dd''T''HH:mm:ss'),'fin','','T1inicial',NaN, ...
    'uLimite',planta.uMax,'muestras',0,'T1max',NaN,'estado','iniciado','detalle','', ...
    'apagadoConfirmado',false,'csv',[base '.csv']);
fid = fopen(r.csv,'a');                        % 'a': cada linea llega al disco
cierre = onCleanup(@() fclose(fid));
apagado = onCleanup(@() planta.apagar());
fprintf(fid,'t_s,T1_C,u_pct,ref_C,TQ_est_C,TS_est_C,TH_est_C,fase\n');
try
    Tant = median(arrayfun(@(~) planta.leerT1(),1:5));
    r.T1inicial = Tant;  r.T1max = Tant;  energia = 0;  reloj = tic;
    for k = 0:round(durMax/c.Ts)
        t = k*c.Ts;
        if planta.modo == "real"
            pause(max(0,t-toc(reloj)));
            if toc(reloj)-t > c.retrasoMax, error('tclab:retraso','Muestra atrasada.'); end
            t = toc(reloj);
        end
        if isfile(c.paro), error('tclab:paro','Paro solicitado.'); end
        T1 = planta.leerT1();
        if ~isfinite(T1) || T1 < c.Tmin || abs(T1-Tant) > c.salto
            error('tclab:sensor','Lectura no plausible: %.2f C.',T1);
        elseif T1 >= c.Tcorte
            error('tclab:corteTermico','T1 = %.2f C.',T1);
        end
        [u,i] = ley(t,T1);
        u = planta.aplicar(u);
        fprintf(fid,'%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d\n',t,T1,u,i.ref,i.xh,i.fase);
        r.muestras = k+1;  r.T1max = max(r.T1max,T1);  Tant = T1;
        energia = energia + u*c.Ts;
        if energia > c.energiaSinRespuesta && r.T1max-r.T1inicial < 2
            error('tclab:sinRespuesta','Se calienta pero T1 no sube.');
        end
        if i.fin, break, end
        planta.avanzar();
    end
    r.estado = 'completo';
catch ME
    r.estado = 'abortado';  r.detalle = [ME.identifier ': ' ME.message];
end
r.apagadoConfirmado = planta.apagar();
r.fin = char(datetime('now'),'yyyy-MM-dd''T''HH:mm:ss');
f = fopen([base '.json'],'w');  fprintf(f,'%s',jsonencode(r,'PrettyPrint',true));  fclose(f);
fprintf('%s: %s, %d muestras, T1max=%.2f C, apagado=%d %s\n',r.nombre, ...
    r.estado,r.muestras,r.T1max,r.apagadoConfirmado,r.detalle);
end

function i = info(ref, xh, fase, fin)
i = struct('ref',ref,'xh',xh,'fase',fase,'fin',fin);
end

%% ===== 3. Identificacion (puntos 1 a 3) =====
function hardware(puerto)
if nargin < 1, puerto = ""; end
p = conexion_tclab("real",puerto);
T = zeros(40,1);  dt = T;
for i = 1:40, q = tic; T(i) = p.leerT1(); p.aplicar(0); dt(i) = toc(q); end
fprintf('T1 = %.2f C, std %.3f C, ciclo mediano %.3f s, max %.3f s, apagado=%d\n', ...
    mean(T),std(T),median(dt),max(dt),p.apagar());
end

function r = excitar(modo, puerto)
if nargin < 2, puerto = ""; end
if nargin < 1, modo = "simulada"; end
c = config();
pl = conexion_tclab(modo,puerto,modelo(nominal(),c.Ts));
r = correr(pl,'excitacion',@ley,780);
    function [u,i] = ley(t,~)
        niveles = [30 10 35 20];  cambio = [0 180 360 500];
        u = niveles(find(t >= cambio,1,'last'));
        i = info(NaN,nan(3,1),0,false);
    end
end

function s = identificar()
c = config();  p1 = fullfile(c.datos,"previos");  p5 = p1;   % datos de la etapa con Copilot
% 121108 se usa hasta 790 s: luego T1 cae 11 C con u casi constante
% (perturbacion externa o falla de alimentacion).
L = {fullfile(p1,'datos_parte1_u10_pct_20261216_062131.mat'),Inf,true
     fullfile(p1,'datos_parte1_u15_pct_20261216_035549.mat'),Inf,true
     fullfile(p5,'observador_parte5_parcial_20261216_111044.mat'),Inf,true
     fullfile(p1,'datos_parte1_u20pct.mat'),Inf,false
     fullfile(p1,'datos_parte1_u15pct.mat'),Inf,false
     fullfile(p5,'observador_parte5_parcial_20261216_121108.mat'),790,false
     fullfile(p5,'observador_parte5_parcial_20261216_124703.mat'),Inf,false};
D = cellfun(@cargarMat,L(:,1),L(:,2));  aj = [L{:,3}]';
e = dir(fullfile(c.datos,'excitacion_real_*.csv'));
for i = 1:numel(e)                             % solo ensayos completos
    f = fullfile(e(i).folder,e(i).name);  j = jsondecode(fileread(strrep(f,'.csv','.json')));
    if strcmp(j.estado,'completo'), D(end+1,1) = cargarCsv(f); aj(end+1,1) = false; end %#ok<AGROW>
end

nom = nominal();  libres = {'Ku','KQHS','KQA','KAHS','mH'};
[p,q] = ajustar(D(aj),nom,libres);
T = tabla(D,aj,nom,p);  disp(T)
origen = "datos previos";
nuevo = startsWith(T.ensayo,"excitacion") & ~aj;
if any(~(T.RMSE_ajustado(nuevo) < 1))
    fprintf('El ensayo nuevo no cumple RMSE < 1 C: se reajusta con el.\n');
    aj = nuevo;  [p,q] = ajustar(D(aj),nom,libres);
    T = tabla(D,aj,nom,p);  disp(T);  origen = "ensayo nuevo";
end
m = modelo(p,c.Ts);
s = struct('p',p,'factores',exp(q),'libres',{libres},'origen',origen, ...
    'tau',sort(-1./eig(m.A))','ganancia',-m.C*(m.A\m.B),'tabla',T);
save(fullfile(c.datos,'modelo.mat'),'-struct','s');
fprintf('Factores: %s\ntau [s] = %s, ganancia = %.4f C/%%\n', ...
    strjoin(compose('%s x%.3f',string(libres'),exp(q)')',', '),mat2str(s.tau,4),s.ganancia);
fig = figure('Visible','off','Color','w','Position',[0 0 1200 900]);
tiledlayout(fig,'flow','TileSpacing','compact');
usos = ["validación","ajuste"];
for i = 1:numel(D)
    nexttile;  d = D(i);  plot(d.t,d.y,'Color',[.6 .6 .6]);  hold on
    plot(d.t,d.Ta+respuesta(d,nom),'r--',d.t,d.Ta+respuesta(d,p),'b','LineWidth',1.3);
    title(d.nombre+" ("+usos(aj(i)+1)+")",'Interpreter','none','FontSize',8);
    xlabel('t (s)');  ylabel('T_1 (°C)');  grid on
end
legend('medido','nominal (guía)','ajustado','Location','southeast');
guardar(fig,'identificacion');
end

function [p,q] = ajustar(D, nom, libres)
costo = @(q) mean(arrayfun(@(d) rmse1(d,poner(nom,libres,q))^2,D)) + 1e-3*sum(q.^2);
op = optimset('MaxFunEvals',3000,'MaxIter',3000,'TolX',1e-5,'TolFun',1e-7);
q = zeros(1,numel(libres));
for i = 1:3, q = fminsearch(costo,q,op); end
p = poner(nom,libres,q);
end
function p = poner(p, libres, q)
for i = 1:numel(q), p.(libres{i}) = p.(libres{i})*exp(q(i)); end
end
function y = respuesta(d, p)
m = modelo(p,1);  [b,a] = ss2tf(m.Ad,m.Bd,m.C,0);  y = filter(b,a,d.u);
end
function e = rmse1(d, p), e = sqrt(mean((d.Ta+respuesta(d,p)-d.y).^2)); end
function T = tabla(D, aj, nom, p)
T = table([D.nombre]',aj,arrayfun(@(d) rmse1(d,nom),D),arrayfun(@(d) rmse1(d,p),D), ...
    'VariableNames',{'ensayo','en_ajuste','RMSE_nominal','RMSE_ajustado'});
end
function d = cargarMat(f, tmax)
s = load(f);  n = fieldnames(s);  s = s.(n{1});  [~,n] = fileparts(f);
d = malla(s.t_s,s.T1_C,s.u_pct,s.Ta_C,string(n),tmax);
end
function d = cargarCsv(f)
T = readtable(f);  [~,n] = fileparts(f);
j = jsondecode(fileread(strrep(f,'.csv','.json')));
d = malla(T.t_s,T.T1_C,T.u_pct,j.T1inicial,string(n),Inf);
end
function d = malla(t, y, u, Ta, nombre, tmax)
d.t = (0:min(tmax,floor(t(end))))';
d.y = interp1(t,y,d.t,'linear','extrap');
d.u = fillmissing(interp1(t,u,d.t,'previous','extrap'),'nearest');
d.Ta = Ta;  d.nombre = nombre;
end

%% ===== 4. Analisis y diseno (puntos 4 a 7, 12 y Parte 5) =====
function d = disenar()
c = config();  m = modeloAjustado();  Ts = c.Ts;
rc = rank(ctrb(m.Ad,m.Bd));  ro = rank(obsv(m.Ad,m.C));
assert(rc == 3 && ro == 3,'El modelo no es controlable u observable.');
d.m = m;  d.uEq = c.uEq;  d.dxEq = -m.A\(m.B*c.uEq);   % equilibrio - Ta
d.tauFF = [60 45 15];  d.tauInt = [57.5 30 18 12];  d.tauObs = [20 15 10];
d.K = place(m.Ad,m.Bd,exp(-Ts./d.tauFF));
d.p = 1/(m.C*((eye(3)-m.Ad+m.Bd*d.K)\m.Bd));
Aa = [m.Ad zeros(3,1);-m.C 1];  Ba = [m.Bd;0];
assert(rank(ctrb(Aa,Ba)) == 4,'El sistema aumentado no es controlable.');
Ka = place(Aa,Ba,exp(-Ts./d.tauInt));  d.Ki = Ka(1:3);  d.Ka = Ka(4);
d.L = place(m.Ad',m.C',exp(-Ts./d.tauObs))';
save(fullfile(c.datos,'diseno.mat'),'-struct','d');
fprintf('rango ctrb=%d (cond %.2g), obsv=%d (cond %.2g), aumentado=4\n', ...
    rc,cond(ctrb(m.Ad,m.Bd)),ro,cond(obsv(m.Ad,m.C)));
fprintf('A=%s\nB=%s\nAd=%s\nBd=%s\npolos Ad=%s\n',mat2str(m.A,5),mat2str(m.B,5), ...
    mat2str(m.Ad,6),mat2str(m.Bd,5),mat2str(eig(m.Ad)',5));
fprintf('x_eq-Ta=%s\nK=%s p=%.4f\nKi=%s Ka=%.5f\nL=%s\n',mat2str(d.dxEq',4), ...
    mat2str(d.K,5),d.p,mat2str(d.Ki,5),d.Ka,mat2str(d.L',5));
end

%% ===== 5. Ensayo de control alrededor del equilibrio =====
function r = ensayo(ctrl, modo, puerto, escenario, plantaSim)
% Fases: 1 impulso de calentamiento, 2 espera del equilibrio con uEq,
%        3 control con observador.
if nargin < 2, modo = "simulada"; end
if nargin < 3, puerto = ""; end
if nargin < 4, escenario = "protocolo"; end
c = config();  d = load(fullfile(c.datos,'diseno.mat'));  m = d.m;
if nargin < 5, plantaSim = m; end
uMax = 50;  if escenario == "ventilador70", uMax = 70; end   % autorizado por Nicolas
pl = conexion_tclab(modo,puerto,plantaSim,uMax);
uImpulso = 45;  tImpulso = duracionImpulso(m,uImpulso,c.uEq);
fase = 1;  t0 = 0;  Teq = NaN;  hist = [];  xh = zeros(3,1);  xa = 0;
r = correr(pl,char(escenario+"_"+ctrl),@ley,2400);

    function [u,i] = ley(t,T1)
        if fase == 1 && t >= tImpulso, fase = 2; t0 = t; end
        if fase == 1, u = uImpulso; i = info(NaN,nan(3,1),1,false); return, end
        if fase == 2
            hist(end+1,:) = [t T1];
            w = hist(hist(:,1) > t-120,:);
            listo = false;
            if t-t0 >= 240
                lento = polyfit(w(:,1)-w(1,1),w(:,2),1);
                listo = abs(lento(1)) < 0.003;       % 0.36 C en 120 s
            end
            if ~listo
                if t-t0 > 1000, error('tclab:equilibrio','No hubo equilibrio.'); end
                u = c.uEq;  i = info(NaN,nan(3,1),2,false);  return
            end
            Teq = mean(w(w(:,1) > t-60,2));  fase = 3;  t0 = t;
        end
        tc = t-t0;  [ref,du,fin] = guion(escenario,tc);
        y = T1-Teq;
        if ctrl == "ff", v = d.p*ref - d.K*xh;
        else,            v = -d.Ki*xh - d.Ka*xa; end
        us = min(uMax,max(0,c.uEq+v));           % lo que el controlador ordena
        if us == c.uEq+v || (us-c.uEq-v)*(ref-y) > 0
            xa = xa + ref - y;                   % anti-windup condicional
        end
        i = info(Teq+ref,Teq+xh+(d.dxEq-d.dxEq(2)),3,fin);
        xh = m.Ad*xh + m.Bd*(us-c.uEq) + d.L*(y-m.C*xh);
        u = us+du;                               % perturbacion que el lazo no conoce
    end
end

function [ref,du,fin] = guion(escenario, tc)
du = 0;
if startsWith(escenario,"ventilador") || escenario == "soplo"
    ref = 0;  fin = tc >= 900;
else
    ref = 5*(tc >= 30) - 3*(tc >= 300);          % +5 C y luego +2 C
    du = -5*(tc >= 540);                         % -5 % en el actuador
    fin = tc >= 780;
end
end

function tb = duracionImpulso(m, uImp, uEq)
% Duracion que deja el estado mas cerca del equilibrio de uEq a los 60 s.
xe = -m.A\(m.B*uEq);  mejor = Inf;  tb = 0;
for n = 10:300
    x = zeros(3,1);
    for k = 1:n+60, x = m.Ad*x + m.Bd*(uImp*(k<=n)+uEq*(k>n)); end
    if norm(x-xe) < mejor, mejor = norm(x-xe); tb = n*m.Ts; end
end
end

%% ===== 6. Robustez simulada y resultados =====
function robustez()
c = config();  d = load(fullfile(c.datos,'diseno.mat'));  m = d.m;  rng(7);
% Margenes a la entrada de la planta y Monte Carlo de los 11 parametros +-25 %
campos = fieldnames(m.p);  N = 500;
for ctrl = ["ff" "int"]
    [Ac,Bc,Cc] = compensador(d,ctrl);  Ts = m.Ts;
    lazo = -ss(Ac,Bc,Cc,0,Ts)*ss(m.Ad,m.Bd,m.C,0,Ts);
    w = logspace(-4,log10(pi/Ts),4000);
    S = squeeze(abs(1./(1+freqresp(lazo,w))));
    a = allmargin(lazo);  radio = zeros(N,1);
    for k = 1:N
        p = m.p;
        for j = 1:numel(campos), p.(campos{j}) = p.(campos{j})*(0.75+0.5*rand); end
        q = modelo(p,Ts);  radio(k) = max(abs(eig([q.Ad q.Bd*Cc; Bc*q.C Ac])));
    end
    fprintf('%s: estable=%d, MG=%s, MF=%s grados, Ms=%.2f, Monte Carlo estables %d/%d (radio max %.4f)\n', ...
        ctrl,a.Stable,mat2str(a.GainMargin,3),mat2str(a.PhaseMargin,3),max(S),sum(radio<1),N,max(radio));
end
g = [0.85 1 1.15];
for ctrl = ["ff" "int"]
    for k = 1:3
        p = m.p;  p.Ku = p.Ku*g(k);  rng(k);
        r = ensayo(ctrl,"simulada","","protocolo",modelo(p,m.Ts));
        fprintf('  %s ganancia x%.2f: %s\n',ctrl,g(k),jsonencode(metricas(r.csv)));
    end
end
end

function [Ac,Bc,Cc] = compensador(d, ctrl)
m = d.m;
if ctrl == "ff"
    Ac = m.Ad-m.Bd*d.K-d.L*m.C;  Bc = d.L;  Cc = -d.K;
else
    Ac = [m.Ad-m.Bd*d.Ki-d.L*m.C, -m.Bd*d.Ka; 0 0 0 1];
    Bc = [d.L;-1];  Cc = [-d.Ki -d.Ka];
end
end

function x = metricas(csv)
T = readtable(csv);  T = T(T.fase == 3,:);  tc = T.t_s-T.t_s(1);  e = T.ref_C-T.T1_C;
sel = @(a,b) tc >= a & tc < b;
x.e_5C = mean(e(sel(240,300)));  x.e_2C = mean(e(sel(480,540)));
x.e_pert = mean(e(sel(720,780)));
x.sobrepaso = max(movmean(-e(sel(30,300)),5));
x.sobrepaso_baja = max(movmean(e(sel(300,540)),5));
x.caida_pert = max(movmean(e(sel(540,780)),5));
x.IAE = trapz(tc,abs(e));  x.IAE_pert = trapz(tc(sel(540,781)),abs(e(sel(540,781))));
x.ruido_u = std(diff(T.u_pct(sel(230,295))));  x.uMax = max(T.u_pct);  x.uMin = min(T.u_pct);
s = find(sel(30,296) & abs(movmean(e,5)) > 0.5,1,'last');
x.t_est = tc(s)-30;                              % banda de +-0.5 C
end

function resultados()
c = config();  fig = figure('Visible','off','Color','w','Position',[0 0 1000 1000]);
tiledlayout(fig,3,1,'TileSpacing','compact');  ax = [nexttile nexttile nexttile];
nombres = struct('ff','con ganancia de prealimentación','int','con acción integral');  col = struct('ff','r','int','b');
for ctrl = ["ff" "int"]
    f = dir(fullfile(c.datos,"protocolo_"+ctrl+"_real_*.json"));  csv = "";
    for i = 1:numel(f)
        j = jsondecode(fileread(fullfile(f(i).folder,f(i).name)));
        if strcmp(j.estado,'completo'), csv = strrep(fullfile(f(i).folder,f(i).name),'.json','.csv'); end
    end
    if csv == "", fprintf('Sin ensayo real completo: %s\n',ctrl); continue, end
    disp(ctrl);  disp(metricas(csv));
    T = readtable(csv);  T = T(T.fase == 3,:);  tc = T.t_s-T.t_s(1);
    Teq = T.ref_C(1);  n = nombres.(ctrl);
    hold(ax,'on');
    plot(ax(1),tc,T.T1_C-Teq,col.(ctrl),'DisplayName',n);
    plot(ax(2),tc,T.u_pct,col.(ctrl),'DisplayName',n);
    plot(ax(3),tc,T.T1_C-T.TS_est_C,col.(ctrl),'DisplayName',n);
end
tc = 0:780;  plot(ax(1),tc,arrayfun(@(t) guion("protocolo",t),tc),'k--','DisplayName','referencia');
ylabel(ax(1),'T_1 - T_{eq} (°C)');  ylabel(ax(2),'u aplicada (%)');
ylabel(ax(3),'T_1 - T_S estimada (°C)');  xlabel(ax(3),'t (s)');
for a = ax, grid(a,'on'); legend(a,'Location','best'); xline(a,540,':','HandleVisibility','off'); end
guardar(fig,'control_real');
end

function guardar(fig, nombre)
c = config();  exportgraphics(fig,fullfile(c.figuras,[nombre '.pdf']),'ContentType','vector');
close(fig)
end

%% ===== 7. Figuras vectoriales del informe =====
function figurasInforme()
% Contrasta cada ensayo real con su simulacion. Guarda PDF vectorial.
c = config();  d = load(fullfile(c.datos,'diseno.mat'));  m = d.m;
nombre = struct('ff','Retroalimentación de estados con ganancia de prealimentación', ...
    'int','Retroalimentación de estados con acción integral');
azul = [0 .35 .75];  rojo = [.85 .2 .1];  gris = [.55 .55 .55];

% Ensayo de escalones: prediccion del modelo, sin reajuste
f = ultimo('excitacion_real_*');
if f ~= ""
    q = cargarCsv(f);  fig = lienzo(12);  tl = tiledlayout(fig,3,1,'TileSpacing','compact');
    ax = nexttile(tl,[2 1]);  plot(q.t,q.y,'Color',gris,'LineWidth',1.6);  hold on
    plot(q.t,q.Ta+respuesta(q,nominal()),'--','Color',rojo,'LineWidth',1.1);
    plot(q.t,q.Ta+respuesta(q,m.p),'Color',azul,'LineWidth',1.1);
    ylabel('T_1 (°C)');  legend('medido','modelo con valores de la guía','modelo ajustado','Location','southeast');
    ax(2) = nexttile(tl);  stairs(q.t,q.u,'k');  ylabel('u (%)');  ylim([0 50]);  xlabel('t (s)');
    grid(ax,'on');  linkaxes(ax,'x');  guardar(fig,'escalones');
end

% Sensibilidad, incluido el integral descartado
x = d;  Aa = [m.Ad zeros(3,1);-m.C 1];  K = place(Aa,[m.Bd;0],exp(-m.Ts./[40 30 20 12]));
x.Ki = K(1:3);  x.Ka = K(4);  w = logspace(-4,log10(pi/m.Ts),600);
fig = lienzo(7);  semilogx(w,sens(d,"ff",w),'Color',rojo,'LineWidth',1.3);  hold on
semilogx(w,sens(d,"int",w),'Color',azul,'LineWidth',1.3);  semilogx(w,sens(x,"int",w),'--','Color',gris,'LineWidth',1.3);
yline(1.6,':','cota 1.6');  xlabel('\omega (rad/s)');  ylabel('|S(e^{j\omega T_s})|');  grid on
legend('con ganancia de prealimentación','con acción integral, elegido','con acción integral, descartado','Location','northwest');  guardar(fig,'sensibilidad');

% Ensayos de control: medido contra simulado, y estados estimados
for ctrl = ["ff" "int"]
    for esc = ["protocolo" "ventilador" "ventilador70"]
        f = ultimo(esc+"_"+ctrl+"_real_*");  if f == "", continue, end
        R = readtable(f);  t3 = find(R.fase == 3,1);
        fig = lienzo(12);  tl = tiledlayout(fig,3,1,'TileSpacing','compact');
        ax = nexttile(tl,[2 1]);  plot(R.t_s,R.T1_C,'Color',azul);  hold on
        yline(R.ref_C(t3),':');  xline(R.t_s(t3),'k--','inicio del control','LabelVerticalAlignment','bottom');
        plot(R.t_s,R.ref_C,'k--');  ylabel('T_1 (°C)');
        ax(2) = nexttile(tl);  stairs(R.t_s,R.u_pct,'k');  ylabel('u (%)');  ylim([0 50+20*(esc == "ventilador70")]);  xlabel('t (s)');
        grid(ax,'on');  linkaxes(ax,'x');  guardar(fig,char(esc+"_"+ctrl+"_completo"));
        R = R(t3:end,:);  tc = R.t_s-R.t_s(1);  Teq = R.ref_C(1);
        if esc == "protocolo"
            s = simularControl(d,ctrl);
            fig = lienzo(12);  tl = tiledlayout(fig,3,1,'TileSpacing','compact');
            ax = nexttile(tl,[2 1]);  plot(tc,R.T1_C-Teq,'Color',gris,'LineWidth',1.2);  hold on
            plot(s.t,s.y,'Color',azul,'LineWidth',1.2);  stairs(tc,R.ref_C-Teq,'k--');
            xline(540,':','perturbación');  ylabel('T_1 - T_{eq} (°C)');
            legend('medido','simulado','referencia','Location','northeast');  title(nombre.(ctrl));
            ax(2) = nexttile(tl);  stairs(tc,R.u_pct,'Color',gris);  hold on;  stairs(s.t,s.u,'Color',azul);
            ylabel('u (%)');  ylim([0 50]);  xlabel('t desde el inicio del control (s)');
            grid(ax,'on');  linkaxes(ax,'x');  guardar(fig,char("contraste_"+ctrl));
            fprintf('%s: RMSE medido-simulado %.3f C, observador %.3f C\n',ctrl, ...
                sqrt(mean((R.T1_C-Teq-interp1(s.t,s.y,tc,'linear','extrap')).^2)),sqrt(mean((R.T1_C-R.TS_est_C).^2)));
        end
        fig = lienzo(8);  plot(tc,R.TQ_est_C,'Color',rojo);  hold on;  plot(tc,R.T1_C,'Color',gris);
        plot(tc,R.TS_est_C,'Color',azul);  plot(tc,R.TH_est_C,'Color',[.2 .6 .2]);  grid on
        xlabel('t desde el inicio del control (s)');  ylabel('temperatura (°C)');
        legend('T_Q estimada','T_S medida (T_1)','T_S estimada','T_H estimada','Location','eastoutside');
        guardar(fig,char(esc+"_"+ctrl+"_estados"));
    end
end
end

function s = simularControl(d, ctrl)     % lazo nominal, sin ruido
m = d.m;  x = zeros(3,1);  xh = x;  xa = 0;  s.t = (0:780)';  s.y = s.t;  s.u = s.t;
for k = 1:781
    [ref,du] = guion("protocolo",s.t(k));  y = m.C*x;
    if ctrl == "ff", v = d.p*ref-d.K*xh; else, v = -d.Ki*xh-d.Ka*xa; end
    us = min(50,max(0,d.uEq+v));
    if us == d.uEq+v || (us-d.uEq-v)*(ref-y) > 0, xa = xa+ref-y; end
    xh = m.Ad*xh+m.Bd*(us-d.uEq)+d.L*(y-m.C*xh);
    s.y(k) = y;  s.u(k) = us+du;  x = m.Ad*x+m.Bd*(us+du-d.uEq);
end
end

function S = sens(d, ctrl, w)
[Ac,Bc,Cc] = compensador(d,ctrl);  m = d.m;  z = exp(1i*w*m.Ts);
L = -arrayfun(@(q) (Cc*((q*eye(size(Ac))-Ac)\Bc))*(m.C*((q*eye(3)-m.Ad)\m.Bd)),z);
S = abs(1./(1+L));
end

function f = ultimo(patron)              % ultimo ensayo completo
c = config();  e = dir(fullfile(c.datos,patron+".json"));  f = "";
for i = 1:numel(e)
    g = fullfile(e(i).folder,e(i).name);  j = jsondecode(fileread(g));
    if strcmp(j.estado,'completo'), f = string(strrep(g,'.json','.csv')); end
end
end
function fig = lienzo(alto)
fig = figure('Visible','off','Color','w','Units','centimeters','Position',[0 0 16 alto]);
end

function rafagas()
% Pruebas con ventilador. Inicio y fin de cada rafaga, en s desde el cierre del
% lazo, leidos del cambio brusco de T1 y coherentes con los avisos de Nicolas.
% Para un ensayo nuevo, agregar una fila con su archivo y sus tiempos.
c = config();
E = {"ventilador",   50, "ventilador_int_real_20261219_021917_154",   [124 293;476 668]
     "ventilador70", 70, "ventilador70_int_real_20261219_045822_127", [140 291;470 639]
     "soplo",        50, "soplo_int_real_20261219_053538_180",            [113 203;448 538]};
fc = lienzo(12);  tc = tiledlayout(fc,2,2,'TileSpacing','compact');  ac = gobjects(2,2);
for k = 1:4, ac(k) = nexttile(tc); hold(ac(k),'on'); grid(ac(k),'on'); end   % ac(k,1): T1; ac(k,2): u
col = {[.85 .2 .1],[0 .35 .75]};
for n = 1:size(E,1)
    lim = E{n,2};  raf = E{n,4};  f = fullfile(c.datos,E{n,3}+".csv");
    if ~isfile(f), continue, end
    R = readtable(f);  R = R(R.fase == 3,:);  t = R.t_s-R.t_s(1);  e = R.T1_C-R.ref_C;
    fin = [raf(2,1) t(end)+1];  es = movmean(e,5);
    fig = lienzo(12);  tl = tiledlayout(fig,3,1,'TileSpacing','compact');
    ax = nexttile(tl,[2 1]);  plot(t,R.T1_C,'Color',[0 .35 .75],'LineWidth',1.2);  hold on
    plot(t,R.ref_C,'k--');  ylabel('T_1 (°C)');
    ax(2) = nexttile(tl);  stairs(t,R.u_pct,'k');  hold on;  yline(lim,':');
    ylim([0 1.1*lim]);  ylabel('u (%)');  xlabel('t desde el inicio del control (s)');
    for a = ax, for k = 1:2, xregion(a,raf(k,1),raf(k,2),'FaceColor',[.3 .7 .9]); end, grid(a,'on'); end
    quien = ["ventilador encendido" "soplo"];
    legend(ax(1),'medido','referencia',quien(1+(n == 3)),'Location','southeast');
    linkaxes(ax,'x');  xlim(ax(1),[0 1050]);  guardar(fig,char(E{n,1}));
    b = t < 120;  fprintf('%s, sin ventilador: error medio %.3f C, std %.3f C, Teq %.2f C\n',E{n,1},mean(e(b)),std(e(b)),R.ref_C(1));
    for k = 1:2
        on = t >= raf(k,1) & t < raf(k,2);  off = t >= raf(k,2) & t < fin(k);  tf = t(off);  ef = es(off);
        ult = t >= raf(k,2)-60 & t < raf(k,2);
        v = t >= raf(k,1)-20 & t < raf(k,1)+330;  nom = sprintf('límite de %d %%',lim);
        if n < 3                               % contraste entre limites
        plot(ac(k,1),t(v)-raf(k,1),es(v),'Color',col{n},'LineWidth',1.2,'DisplayName',nom);
        xline(ac(k,1),diff(raf(k,:)),'--','Color',col{n},'HandleVisibility','off');
        stairs(ac(k,2),t(v)-raf(k,1),R.u_pct(v),'Color',col{n},'DisplayName',nom);
        end
        ton = t(on);  eon = es(on);  [emin,im] = min(eon);  pen = polyfit(ton(ton > raf(k,1)+60),eon(ton > raf(k,1)+60),1);
        d1 = find(eon > -1 & ton > ton(im),1);  rec = NaN;  if ~isempty(d1), rec = ton(d1)-raf(k,1); end
        fprintf('  vuelve a -1 C soplando a los %.0f s; u media 30 s finales %.1f, u max %.1f; error medio 30 s finales %.2f; 10 s finales %.2f\n', ...
            rec,mean(R.u_pct(t >= raf(k,2)-30 & t < raf(k,2))),max(R.u_pct(on)),mean(e(t >= raf(k,2)-30 & t < raf(k,2))),mean(eon(end-9:end)));
        fprintf('  minimo a los %.0f s; de ahi al final %+.2f C; pendiente desde 60 s %+.2f C/min\n',ton(im)-raf(k,1),mean(eon(end-9:end))-emin,60*pen(1));
        s = find(abs(ef) > 0.5,1,'last');  r = find(ef > -0.5,1);
        fprintf('Rafaga %d: %d s, error min %.2f C, ultimos 60 s %.2f C con u=%.1f, en el tope %.0f %%; regreso %.0f s, sobrepaso %.2f C, asentado %.0f s\n', ...
            k,diff(raf(k,:)),min(es(on)),mean(e(ult)),mean(R.u_pct(ult)),100*mean(R.u_pct(on) >= lim-.1),tf(r)-raf(k,2),max(ef),tf(s)+1-raf(k,2));
    end
    u = t > t(end)-60;  fprintf('Ultimos 60 s: error medio %.3f C; T_H estimada minima %.1f C\n',mean(e(u)),min(R.TH_est_C));
end
for k = 1:2
    title(ac(k,1),sprintf('Ráfaga %d',k));  yline(ac(k,1),0,'k:','HandleVisibility','off');
    xlabel(ac(k,2),'t desde que empieza la ráfaga (s)');  ylim(ac(k,1),[-8.5 3.5]);  ylim(ac(k,2),[0 77]);  xlim(ac(k,:),[-20 330]);
end
ylabel(ac(1,1),'T_1 - referencia (°C)');  ylabel(ac(1,2),'u (%)');  legend(ac(1,2),'Location','northeast');
guardar(fc,'ventilador_50_70');
end

%% ===== 8. Pruebas de seguridad, sin hardware =====
function pruebas()
c = config();  m = modelo(nominal(),c.Ts);  rng(1);
casos = {"normal",      15,  "",             '',                 true
         "satura",      500, "",             'corteTermico',     true
         "no finita",   NaN, "",             'uInvalida',        true
         "sensor",      20,  "sensor",       'sensor',           true
         "calentador",  20,  "calentador",   'sinRespuesta',     true
         "enlace",      20,  "comunicacion", 'comunicacion',     false
         "paro",        -1,  "",             'paro',             true};
for k = 1:size(casos,1)
    pl = conexion_tclab("simulada","",m);  pl.falla = casos{k,3};  u0 = casos{k,2};
    r = correr(pl,'prueba',@ley,600);
    M = readmatrix(r.csv,'NumHeaderLines',1);
    if isfile(c.paro) && u0 < 0, delete(c.paro); end
    assert(contains(r.detalle,casos{k,4}) && ...
        strcmp(r.estado,'completo') == isempty(casos{k,4}),'Fallo: %s',casos{k,1});
    assert(r.apagadoConfirmado == casos{k,5},'Apagado mal reportado: %s',casos{k,1});
    assert(size(M,1) == r.muestras && (isempty(M) || max(M(:,3)) <= 50));
end
assert(abs(-m.C*(m.A\m.B)-0.99954) < 1e-4);
for lim = [50 70]                              % el limite pedido se respeta
    pl = conexion_tclab("simulada","",m,lim);  assert(pl.aplicar(500) == lim);  pl.apagar();
end
rechazo = false;
try conexion_tclab("simulada","",m,71); catch ME, rechazo = strcmp(ME.identifier,'tclab:limite'); end
assert(rechazo,'Se acepto un limite mayor de 70.');
delete(fullfile(c.datos,'prueba_simulada_*'));
fprintf('PRUEBAS OK: %d casos\n',size(casos,1));
    function [u,i] = ley(t,~)
        u = u0;  i = info(NaN,nan(3,1),0,false);
        if u0 < 0, u = 10; if t == 10, fclose(fopen(c.paro,'w')); end, end
    end
end
