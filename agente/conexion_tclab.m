classdef conexion_tclab < handle
%CONEXION_TCLAB Unico punto de acceso al TCLab (o a una planta simulada).
%   P = conexion_tclab("real","COM5")          puerto vacio: lo busca MATLAB
%   P = conexion_tclab("simulada","",modelo)   modelo con Ad, Bd, Ts
%   Solo canal 1. El sensor 2 esta averiado: H2 queda siempre en 0.
    properties (Constant)
        uMin = 0             % [%]
        uTecho = 70          % [%] nadie puede pedir un limite mayor
        escalaH1 = 0.9       % igual que Codigos/Base/tclab.m
        nLecturas = 10       % promedio por muestra; 1 LSB del ADC = 0.49 C
    end
    properties (SetAccess = private)
        modo
        uMax = 50            % [%] limite de la guia; 70 solo en "ventilador70"
        uAplicada = 0
        apagadoConfirmado = false
    end
    properties                 % solo para la planta simulada
        falla = ""             % "comunicacion", "sensor" o "calentador"
        Ta = 25
        x = zeros(3,1)
    end
    properties (Access = private)
        puerto
        a
        m
    end
    methods
        function obj = conexion_tclab(modo, puerto, modelo, uMax)
            if nargin > 3
                assert(isscalar(uMax) && uMax > 0 && uMax <= obj.uTecho, ...
                    'tclab:limite','Limite de u no permitido.');
                obj.uMax = uMax;
            end
            obj.modo = string(modo);
            if nargin > 1, obj.puerto = string(puerto); else, obj.puerto = ""; end
            if obj.modo == "simulada", obj.m = modelo; else, obj.conectar(); end
            obj.apagar();
        end
        function T = leerT1(obj)
            if obj.modo == "simulada"
                obj.fallar();
                if obj.falla == "sensor", T = 0; return, end
                v = (obj.Ta + obj.x(2) + 0.25*randn(1,obj.nLecturas))/100;
                v = round(v*1023/5)*5/1023;
            else
                v = zeros(1,obj.nLecturas);
                for i = 1:numel(v), v(i) = readVoltage(obj.a,'A0'); end
            end
            T = 100*mean(v);                              % LM35
        end
        function u = aplicar(obj, u)
            if ~isscalar(u) || ~isfinite(u)
                error('tclab:uInvalida','La accion de control no es finita.');
            end
            u = min(obj.uMax, max(obj.uMin, u));
            obj.apagadoConfirmado = false;
            obj.escribir(u);
            obj.uAplicada = u;
        end
        function avanzar(obj)
            if obj.modo == "simulada"
                obj.x = obj.m.Ad*obj.x + obj.m.Bd*obj.uAplicada*(obj.falla ~= "calentador");
            end
        end
        function ok = apagar(obj)
            % Si el enlace cayo, reconecta: abrir el puerto reinicia el Uno
            % y deja las salidas sin accionar.
            obj.apagadoConfirmado = false;
            for intento = 1:3
                try
                    if intento > 1, obj.conectar(); end
                    obj.escribir(0);
                    obj.uAplicada = 0;
                    obj.apagadoConfirmado = true;
                    break
                catch
                    if obj.modo == "real", pause(2); end
                end
            end
            ok = obj.apagadoConfirmado;
            if ~ok
                fprintf(2,['ALERTA: APAGADO SIN CONFIRMAR. ' ...
                    'Desconecte YA la fuente de 12 V.\n']);
            end
        end
        function delete(obj)
            if ~isempty(obj.modo) && ~obj.apagadoConfirmado, obj.apagar(); end
        end
    end
    methods (Access = private)
        function conectar(obj)
            if obj.modo == "simulada", return, end
            obj.a = [];
            if obj.puerto == "", obj.a = arduino();
            else, obj.a = arduino(char(obj.puerto),'Uno'); end
        end
        function escribir(obj, u)
            if obj.modo == "simulada", obj.fallar(); return, end
            writePWMDutyCycle(obj.a,'D5',0);
            writePWMDutyCycle(obj.a,'D3',u*obj.escalaH1/100);
        end
        function fallar(obj)
            if obj.falla == "comunicacion"
                error('tclab:comunicacion','Enlace perdido (simulado).');
            end
        end
    end
end
