# Bitácora

Horas locales (UTC−5). Inicio de la sesión: **2026-12-18 23:44**.

## Cómo guió la persona (resumen)

| # | Guía |
|---|---|
| 1–4 | Preguntas iniciales; autorizó instalar Poppler y convertir las guías a Markdown |
| 5 | Objetivo: que el agente controle el TCLab con el modelo de 3 estados. Libertad total, arnés propio, informe y proceso replicable en GitHub |
| 6 | Condensar el código en pocos archivos; trabajar en el equilibrio; validar en la planta; solo transistor 1; ofreció el ventilador |
| 7 | Meta: controlador robusto. Informe nuevo de una columna con métricas; permitió borrar lo de Copilot; usar a Rivadeneira; crear el repositorio |
| 8 | Conectó la fuente de 12 V, que faltaba |

## Decisiones del agente que no están en las guías

1. Ensayos en un proceso aparte, con CSV escrito muestra a muestra y archivo `PARAR`.
2. Protecciones: corte a 70 °C (heredado), sensor no plausible, salto > 10 °C, calentador sin respuesta y reconexión para apagar.
3. Parámetros libres: Ku, KQHS, KQA, KAHS y mH, con penalización por alejarse del valor nominal.
4. Ajustar con 3 ensayos previos y validar con otros 4. En `121108` se usa hasta 790 s: después T1 cae 11 °C con u casi constante.
5. Punto de operación u_eq = 20 %: deja margen hacia 0 y hacia 50 %.
6. Ts = 1 s y no 0.35 s: cumple la regla de Rivadeneira (sec. 2.5.2) con el polo más rápido, de 10 s.
7. Calentar primero con 45 % para llegar antes al equilibrio, y medir T_eq en vez de calcularla.
8. Perturbación de −5 % en el actuador, idéntica para ambos controladores.
9. Anti-windup condicional.
10. Cota de robustez Ms ≤ 1.6 y Monte Carlo de ±25 % en los 11 parámetros.
11. Descartar el primer integral (polos en 40, 30, 20 y 12 s): Ms = 5.3, margen de fase de 20.6° e inestable en 161 de 500 plantas.
12. Integral definitivo por barrido de polos: 57.5, 30, 18 y 12 s.

## Cronología

| Hora | Hecho |
|---|---|
| 23:59 | Empieza el trabajo en el arnés |
| 00:01 | Primera versión: 9 pruebas de seguridad en verde; primer ajuste del modelo |
| 00:13 | Todo fusionado en dos archivos. Errores propios corregidos: archivos con el mismo nombre, lectura de CSV vacíos y ventana del tiempo de establecimiento |
| 00:17 | Primer intento de conexión: COM5 ocupado. No se aplicó potencia |
| 00:19 | El análisis de robustez descarta el primer integral |
| 00:20 | Integral definitivo: Ms = 1.55, margen de fase de 48°, 500 de 500 plantas estables (simulado) |
