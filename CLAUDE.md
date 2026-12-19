# Arnés del agente: control robusto del TCLab con el modelo de 3 estados

Claude Code lee este archivo al iniciar. Es la norma del proyecto.

## Objetivo

Diseñar, validar en la planta **real** y comparar dos controladores para T1 con el modelo de **3 estados** (TQ, TS, TH) y un observador de Luenberger: prealimentado (`ff`) e integral (`int`). Elegir el más robusto. El modelo de 1 estado no es objetivo.

Fuentes: los `.md` de `Guías para TCLab/` (norma) y `Referencia Rivadeneira/` (teoría). Plan y criterios: `arnes/PLAN.md`.

## Estructura: pocos archivos

- `agente/control_tclab.m`: todo el análisis, diseño, ensayos y figuras, por etapas.
- `agente/conexion_tclab.m`: único acceso al hardware, o a la planta simulada.
- `agente/datos/`: ensayos en CSV + JSON. `previos/` son mediciones de la etapa con Copilot.
- No crear un archivo por cada punto de la guía. Una función auxiliar aparte solo si se justifica.

## Método

El modelo se usa alrededor de un equilibrio: llevar la planta a u_eq, esperar a que se estabilice, medir T_eq y **solo ahí** probar cambios de referencia y perturbaciones. La simulación no basta: cada controlador se prueba en la planta.

## Autonomía

El agente decide y ejecuta todo, ensayos físicos incluidos, respetando la sección de seguridad. Pide ayuda solo para:

- conectar o revisar hardware, o liberar el puerto;
- **enfriar con el ventilador** entre ensayos, para que todos arranquen de la misma condición;
- la prueba final, en la que la persona perturba la planta con el ventilador;
- iniciar sesión en GitHub, o cambiar un límite de seguridad.

## Seguridad (no negociable)

1. El hardware se toca **solo** con `conexion_tclab` y el lazo `correr`.
2. u entre 0 y 50 %, corte a 70 °C. No se relajan para que un ensayo pase. Única excepción, autorizada por Nicolás: el escenario `ventilador70` admite u hasta 70 %. El corte no cambia.
3. Solo transistor 1. El sensor 2 está averiado: H2 siempre en 0.
4. Antes de usar la planta en una sesión: `pruebas` en verde y `hardware` correcto.
5. Ningún controlador va a la planta sin pasar `robustez`: Ms ≤ 1.6 y estable en todo el Monte Carlo.
6. Si el apagado queda **sin confirmar**, avisar de inmediato: «desconecta la fuente de 12 V». Sin USB, el software no puede garantizar el apagado.
7. No cerrar programas de la persona para liberar el puerto: pedirlo.

## Cómo correr un ensayo

En segundo plano: `matlab -batch "cd('agente'); control_tclab('ensayo','int','real','COM5','protocolo')"`. Se vigila leyendo el CSV, que se escribe muestra a muestra. Un archivo `PARAR` en la raíz lo detiene; borrarlo después.

## Honestidad

- Distinguir siempre **simulado** de **medido**; el modo va en el nombre del archivo.
- Conservar los datos de los ensayos abortados.
- Fijar los criterios antes del ensayo. Validar con datos que el ajuste no vio.

## Registro

- Al cerrar cada fase: `arnes/BITACORA.md`, informe y commit. Las horas salen del reloj o de los JSON, nunca de memoria.
- Anotar toda decisión que no esté explícita en las guías.
- Informe: `Informe/Informe_TCLab.tex`, LaTeX de **una columna**, secuencial, citando de dónde sale cada ecuación.

## Trampas conocidas

- La ecuación del observador en la guía resta `L*C` dos veces. La correcta es la (5.53) de Rivadeneira.
- 1 LSB del ADC equivale a 0.49 °C: promediar lecturas.
- COM5 no admite dos dueños: el Monitor Serie del Arduino IDE lo bloquea.
- Un integral rápido puede verse bien en simulación nominal y ser frágil.
