# Plan de trabajo

Criterios fijados el 2026-12-19, antes del primer ensayo del agente en la planta.

| Fase | Qué se hace | Planta | Criterio de salida |
|---|---|:---:|---|
| F0 | Arnés, pruebas de seguridad y enlace | sí (u = 0) | `pruebas` en verde; T1 con desviación < 0.5 °C; apagado confirmado; ciclo < Ts/2 |
| F1 | Ajustar 5 parámetros con datos previos | no | RMSE de validación < 1 °C |
| F2 | Ensayo nuevo con escalones de u | sí | RMSE < 1 °C sin usarlo en el ajuste. Si falla, reajustar con él y validar con los datos previos |
| F3 | Linealizar, discretizar, controlabilidad, observabilidad, observador y dos controladores | no | Ms ≤ 1.6; estable en 500 plantas con parámetros ±25 %; u entre 0 y 50 % |
| F4 | Controlador prealimentado: protocolo completo | sí | Ensayo completo; se reporta su error estacionario |
| F5 | Controlador integral: mismo protocolo | sí | Error medio < 0.5 °C en los últimos 60 s de cada tramo; sobrepaso < 2 °C; u ≤ 50 % |
| F6 | Comparar y elegir | no | Decisión con métricas medidas |
| F7 | Perturbación real con ventilador | sí | Con el controlador elegido, T1 vuelve a ±1 °C de la referencia con el ventilador puesto, si u no se satura |
| F8 | Informe y publicación | no | Otra persona puede repetirlo con el `README.md` |

**Protocolo (F4 y F5):** calentar hasta el equilibrio de u = 20 %, medir T_eq y, desde ahí, +5 °C a los 30 s, +2 °C a los 300 s y perturbación de −5 % en el actuador a los 540 s; termina a los 780 s.
