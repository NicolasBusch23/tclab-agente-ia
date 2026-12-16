# Arnés para Agente de IA (Github Copilot) - Planta TCLab

## Reglas operativas adicionales
1. **Operación autónoma con supervisión ocasional:** Trabajar de forma independiente por bloques completos (programación, simulación, optimización, exportación de gráficas vectoriales `.pdf` y redacción LaTeX), sin solicitar confirmación para decisiones técnicas rutinarias. Avisar al usuario únicamente antes de iniciar una prueba física nueva, cuando sea necesario que encienda o apague el ventilador externo, o si falla la comunicación con Arduino.
2. **Monitoreo y autorización térmica:** Todos los scripts experimentales deben imprimir en tiempo real en la Command Window de MATLAB, para cada muestra, el tiempo transcurrido, `T1` y la potencia aplicada `u`, con un formato similar al de `Códigos/Base/Curva.m`. Antes de cada prueba física, leer la temperatura actual de `T1` como referencia ambiental `Ta`, mostrarla explícitamente en el chat y esperar la confirmación explícita del usuario antes de aplicar cualquier potencia `u > 0`. Sin confirmación, no aplicar potencia.
3. **Control de versiones:** Inicializar Git en la raíz del proyecto si aún no existe y mantener un `.gitignore` que descarte temporales de LaTeX y binarios innecesarios, pero conserve los scripts `.m`, datos `.mat`, figuras `.pdf`, el informe `.tex` y el arnés. Crear commits descriptivos al terminar cada bloque o parte (Partes 0 a 5). Crear un remoto de GitHub es opcional y solo se hará si hay autenticación disponible.

## 1. Objetivo General y Entregable Final
Ejecutar secuencialmente las actividades de las **Partes 0, 1, 2, 3, 4 y 5** de la guía de laboratorio del TCLab y consolidar todos los resultados en un **informe secuencial en LaTeX con formato IFAC** (`Informe/Informe_TCLab_IFAC.tex`)[cite: 5, 6, 7, 8, 9, 10]. El informe es para el curso de Control: Análisis en Variables de Estado. 

## 2. Estado del Hardware y Restricciones Físicas (Hard Constraints)
1. **Estado operativo de canales (CRÍTICO):**
   - **Canal 1 (Heater 1 + Sensor 1):** Operativo y verificado con `Códigos/Base/Curva.m`. Usar **exclusivamente** este canal (configuración SISO) para todas las pruebas de adquisición, identificación y control.
   - **Canal 2 (Heater 2 + Sensor 2):** **AVERIADO** (el sensor de temperatura no toma lecturas apropiadas).
2. **Límite de potencia (Duty Cycle):** En diseño y operación de controladores (Partes 3, 4 y 5), la acción de control total $u(k) = u_{eq} + \Delta u(k)$ no debe sobrepasar el $50\%$ de su límite máximo según la guía[cite: 8]. Nunca aplicar $u > 60\%$ sin autorización explícita[cite: 5].
3. **Corte térmico y limpieza garantizada:** Monitorear continuamente la temperatura del Sensor 1 ($T_1$); si supera $70\text{ }^\circ\text{C}$, apagar inmediatamente ambos calentadores (`writePWMDutyCycle` a `0`) y abortar[cite: 5, 31]. Todo script de hardware debe usar `onCleanup` para garantizar el apagado al terminar o fallar.

## 3. Arquitectura del Proyecto y Entregables LaTeX
- `Códigos/Base/`: Scripts de referencia (`Curva.m`, `prueba.m`). **Solo lectura; nunca modificar ni borrar**[cite: 47].
- `Códigos/Parte 0/` a `Códigos/Parte 5/`: Scripts modulares y registros `.mat` de cada fase[cite: 47].
- `Informe/figuras/`:
  - **Gráficas propias (simulación y experimentos):** Exportar directamente desde MATLAB en **formato vectorial `.pdf`** (`exportgraphics(gcf, 'Informe/figuras/nombre.pdf', 'ContentType', 'vector')`).
  - **Imágenes de referencia de la guía:** Extraer/recortar de `Guías para TCLab/` (`Guia de Informe TCLab.pdf` y `Presentación TCLab.pdf`) las figuras esquemáticas relevantes (ej. PCB/ubicación de sensores y transistores, diagrama de balance de energía de 1 y 3 estados, curva de establecimiento) en formato `.pdf` o alta resolución dentro de `Informe/figuras/ref_*.pdf`[cite: 5, 28, 34, 47]. El agente tiene autonomía para seleccionar las más pertinentes que enriquezcan la explicación física de la planta.
- `Informe/Informe_TCLab_IFAC.tex` y `Informe/referencias.bib`:
  - Documento en formato doble columna **IFAC** (`ifacconf.cls`).
  - **Navegación interactiva (Hipervínculos):** Configurar `\usepackage[colorlinks=true, linkcolor=blue, citecolor=blue, urlcolor=blue]{hyperref}` (y `\usepackage{cleveref}` si aplica) para que **todas las figuras (`\ref{fig:...}`), tablas (`\ref{tab:...}`), ecuaciones (`\eqref{eq:...}`), secciones y citas bibliográficas (`\cite{...}`) sean clicables** dentro del PDF compilado.

## 4. Protocolo de Enfriamiento Activo (Human-in-the-Loop)
1. **Condición inicial:** Antes de iniciar cada experimento en planta real, verificar que $T_1$ esté dentro de $\pm 0.5\text{ }^\circ\text{C}$ respecto a la temperatura ambiente $T_a$ de la sesión.
2. **Aviso explícito para ventilador externo:** Dado que el usuario trabajará en otras actividades en paralelo, si al finalizar una prueba $T_1 > T_a + 1.5\text{ }^\circ\text{C}$ y se requiere otra corrida física, detener la ejecución y emitir este aviso exacto:
   > **⚠️ ACCIÓN REQUERIDA DEL USUARIO (ENFRIAMIENTO): La temperatura actual T1 es XX.X °C (objetivo: YY.Y °C). Por favor enciende el ventilador externo sobre el TCLab y avísame cuando pueda continuar.**

## 5. Rigor Teórico y Criterios del Período de Muestreo ($T_s$)
Fundamentar cada desarrollo matemático en `Informe_TCLab_IFAC.tex` citando `Referencia Rivadeneira/` (`LibroPSR-Capitulo1.pdf` a `4.pdf`) y bibliografía clásica de control digital (ej. Åström & Wittenmark, *Computer-Controlled Systems*; Franklin, Powell & Workman, *Digital Control of Dynamic Systems*)[cite: 47]:
- **Selección y flexibilidad del período de muestreo $T_s$:** Aunque la guía sugiere $T_s = 0.35\text{ s}$[cite: 7], el parámetro `Ts` debe definirse como variable configurable en todos los scripts y justificarse teóricamente en el informe siguiendo las consideraciones de la parte final del **Capítulo 2 de Rivadeneira** (y teoría de muestreo):
  1. *Teorema de muestreo de Nyquist-Shannon y ancho de banda de lazo cerrado:* Frecuencia de muestreo $\omega_s > 2\omega_B$ (en la práctica, entre $10$ y $30$ veces el ancho de banda deseado o de $4$ a $10$ muestras por tiempo de subida $t_r$ / constante de tiempo dominante $\tau$).
  2. *Costo computacional y esfuerzo de actuación:* Un $T_s$ excesivamente pequeño incrementa la carga de cálculo, amplifica el ruido de cuantización/medición en la acción derivativa o de observación y puede saturar/desgastar el actuador PWM sin mejorar la dinámica térmica lenta.
  3. *Retardo por retención de orden cero (ZOH) y margen de fase:* Un $T_s$ demasiado grande introduce un retardo equivalente de $\approx T_s/2$, degradando el margen de fase y la capacidad de rechazo ante perturbaciones.
  4. *Limitación física de hardware/comunicación serial:* Garantizar que el tiempo de ejecución por ciclo en MATLAB + comunicación USB con Arduino sea estrictamente menor a $T_s$ (verificando con `tic/toc`).
- **Discretización ZOH, Linealización, Propiedades Estructurales y Observador:** Referenciar formalmente la expansión de Taylor alrededor del equilibrio, discretización exacta ZOH ($A_d = e^{A_c T_s}$, $B_d = \int_0^{T_s} e^{A_c \tau} B_c d\tau$), rangos de controlabilidad $\mathcal{C}$ y observabilidad $\mathcal{O}$, asignación de polos discretos ($|z_i| < 1$), acción integral aumentada y principio de separación para el observador de Luenberger[cite: 7, 8, 9, 10].

## 6. Telemetría y Documentación del Arnés en el Informe
Mantener actualizado `Informe/telemetria_agente.json` e incluir una sección metodológica en `Informe_TCLab_IFAC.tex` que:
1. Declare explícitamente el agente utilizado: **GitHub Copilot (modo Agent en Visual Studio Code) conectado a MATLAB R2026b mediante el servidor MCP de MathWorks / MATLAB Agentic Toolkit**.
2. Documente el diseño de este arnés (`copilot-instructions.md`).
3. Reporte una tabla con: marcas de tiempo de inicio y finalización, tiempo total transcurrido, número de autorizaciones de herramientas aprobadas por el usuario y número de intervenciones manuales realizadas.
4. Recuerda incluir en las referencias todo lo del MATLAB Agentic Toolkit