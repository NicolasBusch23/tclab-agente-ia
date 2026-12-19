# Control del TCLab por un agente de IA

Un agente (Claude Code, conectado a MATLAB) diseña y prueba en la planta real dos controladores de temperatura para el TCLab, con un modelo térmico de **3 estados** y un observador de Luenberger. Es un trabajo del curso de Control en Variables de Estado de la Universidad Nacional de Colombia.

**Resultado:** se eligió el controlador por retroalimentación de estados con acción integral. En la planta real mantuvo el error medio por debajo de 0.05 °C y corrigió una perturbación de −5 % en la potencia. El desarrollo completo está en el [informe](Informe/Informe_TCLab.pdf) y el proceso, en la [bitácora](arnes/BITACORA.md).

## Qué hizo cada quien

- **El agente:** el arnés, el código de `agente/`, el análisis, el diseño, los ensayos y la documentación.
- **Nicolás:** el objetivo, la guía del proceso, el montaje físico y el enfriamiento entre ensayos. Sus instrucciones están resumidas en la bitácora.
- **Etapa previa con GitHub Copilot:** sus mediciones se conservan en `agente/datos/previos/`. El resto está en el historial de git.

## Contenido

| Ruta | Qué es |
|---|---|
| `CLAUDE.md` | Arnés: objetivo, reglas de seguridad y método del agente |
| `arnes/PLAN.md` | Fases y criterios de éxito, fijados antes de los ensayos |
| `arnes/BITACORA.md` | Instrucciones recibidas, decisiones y cronología |
| `agente/control_tclab.m` | Identificación, análisis, diseño, ensayos y figuras |
| `agente/conexion_tclab.m` | Acceso al hardware, o a una planta simulada |
| `Informe/` | Informe en PDF y sus fuentes en LaTeX |
| `agente/datos/` | Mediciones en CSV y resumen en JSON |

Las guías del curso y las notas de clase del profesor Rivadeneira no se incluyen, porque son material de sus autores.

## Cómo repetirlo

Se necesita MATLAB (probado en R2026b) con Control System Toolbox. Para la planta real, además, el paquete de soporte para Arduino, un TCLab sobre Arduino Uno y su fuente de 12 V.

Desde la carpeta `agente/`, sin hardware:

```matlab
control_tclab("pruebas")       % protecciones
control_tclab("identificar")   % ajuste del modelo
control_tclab("disenar")       % observador y controladores
control_tclab("robustez")      % márgenes, Monte Carlo y simulación
```

Con la planta (cambiar `COM5` por el puerto propio):

```matlab
control_tclab("hardware", "COM5")                      % lee T1 sin calentar
control_tclab("excitar", "real", "COM5")               % escalones de potencia
control_tclab("ensayo", "ff",  "real", "COM5", "protocolo")
control_tclab("ensayo", "int", "real", "COM5", "protocolo")
control_tclab("resultados")
```

Cada ensayo debe empezar con la planta a temperatura ambiente. Otra planta tendrá otros parámetros, así que primero hay que identificarla: saque de `agente/datos/` los archivos `excitacion_real_*` del repositorio, ejecute `excitar` y después `identificar`, `disenar` y `robustez`. Las ráfagas con ventilador se repiten con el escenario `"ventilador"` (límite de 50 %) o `"ventilador70"` (70 %), y la perturbación suave, con `"soplo"`.

## Seguridad

El transistor se calienta lo suficiente para quemar. El código limita la potencia al 50 %, como pide la guía (70 % solo en `"ventilador70"`), y corta a 70 °C, pero si se pierde la conexión USB no puede garantizar el apagado: en ese caso hay que desconectar la fuente de 12 V. Para detener un ensayo, crear un archivo vacío llamado `PARAR` en la raíz.
