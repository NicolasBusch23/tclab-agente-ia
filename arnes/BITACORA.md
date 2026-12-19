# Bitácora

Horas locales (UTC−5). Inicio de la sesión: **2026-12-18 23:44**.

## Cómo guió la persona

Nicolás intervino con nueve mensajes escritos hasta las 00:25 del 19 de diciembre. Se parafrasean aquí, en orden y sin omitir instrucciones.

### 1 a 4. Punto de partida

- Preguntó cuánto valía la matriz `A` en la sesión de MATLAB conectada. Resultó ser de otro sistema, un circuito eléctrico.
- Preguntó cuál creía el agente que era su objetivo.
- Preguntó si el agente podía leer las guías en PDF o si era mejor pasarlas a Markdown.
- Autorizó instalar Poppler y convertir las dos guías.

### 5. Encargo principal

- **Objetivo:** que el agente, por sí mismo, logre controlar el TCLab con el modelo de **3 variables de estado**. La persona guía; no resuelve.
- **Primer paso:** construir juntos el arnés del agente, antes de controlar.
- **Antecedente:** el trabajo previo con Copilot no le convenció, entre otras cosas porque se centró en el modelo de 1 estado. Puede servir de guía, pero el trabajo principal debe ser del agente.
- **Libertad:** total, ceñida estrictamente al contenido de las guías. La persona solo conecta el Arduino.
- **Autoría:** debe quedar claro qué hizo el agente.
- **Informe:** todos los pasos, la hora de inicio, la duración, las instrucciones recibidas y el arnés construido.
- **Replicabilidad:** alguien externo debe poder repetirlo. Todo se publica en GitHub, a nombre de la persona.

### 6. Correcciones al método

- **Menos archivos:** condensar el control y el análisis en un solo `.m`, más uno de conexión.
- **Validación completa** de un controlador implementado, con ensayos en la planta real y no solo en simulación.
- **Trabajar en el equilibrio:** el modelo es linealizado, así que primero se lleva la planta a su punto de equilibrio y allí se prueban perturbaciones y cambios de referencia.
- **Ventilador:** ofreció enfriar los transistores entre ensayos, para agilizarlos y hacerlos replicables.
- **Prueba final:** el agente trabaja solo hasta el final y entonces llama a la persona, que perturba la planta con un ventilador manual.
- **Contenido del informe:** desarrollo secuencial desde el modelo de 3 estados, con la referencia explícita de donde se tomó; análisis teórico, controlabilidad y observabilidad; propuesta de 2 controladores y evaluación del mejor; y toda decisión que no esté en las guías.
- **Hardware:** usar solo el transistor 1, porque el otro sensor está dañado.

### 7. Alcance, informe y publicación

- **Meta principal:** un controlador **robusto**. El experimento busca ver qué tan hábil es el agente para diseñarlo.
- **Archivos:** matizó lo anterior. Se permiten funciones auxiliares externas, pero no un archivo por cada punto de la guía.
- **Limpieza:** permiso para borrar lo que no sirva de la etapa con Copilot, incluido su informe, y empezar uno nuevo en **una sola columna**.
- **Documentación continua** de los hallazgos, con referencias apropiadas. Sugirió las notas de Rivadeneira para el análisis teórico previo.
- **Métricas:** tiempos, decisiones autónomas, número de mensajes de guía y un resumen de cómo guió.
- **Repositorio:** crearlo en su GitHub, con commits apropiados.

### 8. Fuente de alimentación

- Avisó que la planta no tenía conectada la fuente DC y que ya lo estaba. Recordó que podía pedírsele el ventilador para volver a la condición inicial.

### 9. Durante el primer ensayo real

- Confirmó que cerró el Arduino IDE, que bloqueaba el puerto.
- Pidió que esta sección fuera más extensa, precisa y mejor redactada, y que también estuviera en el informe.
- Autorizó que el repositorio sea **público**.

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
| 00:23 | Puerto libre. Primera lectura real: T1 = 29.33 °C, ciclo de 0.37 s, apagado confirmado |
| 00:23 | Empieza el primer ensayo real del agente: escalones de u |
| 00:25 | Ensayo abortado por la protección: 100 s a 30 % y T1 subió solo 0.4 °C (lo esperado eran varios grados) |
| 00:46 | Repetición: misma falta de respuesta. Se corta a los 91 s por un salto de la lectura a 50.3 °C, mientras la persona reconectaba la planta |
| 00:48 | Tercer intento tras reconectar: T1 sigue sin responder. Las órdenes al pin D3 son idénticas a las del código que sí calentó el 16 de diciembre, así que se sospecha de la alimentación de 12 V o del contacto entre sensor y transistor |
| 00:51 | El tercer intento termina a los 86 s por pérdida de la conexión USB; apagado confirmado tras reconectar |
| 00:59 | La persona corrige la conexión física y la prueba por su cuenta: la planta calienta. COM5 sigue ocupado por su sesión de MATLAB |
| 01:03 | Puerto libre, T1 = 29.34 °C. Empieza el ensayo de escalones; T1 sube 5.9 °C en 64 s |
| 01:07 | Repositorio público creado y subido a GitHub, sin las guías ni las notas de clase |
| 01:16 | Ensayo de escalones completo: 781 muestras, T1 máx. 51.5 °C, apagado confirmado |
| 01:17 | **F2 superada.** El modelo, ajustado solo con datos del 16 de diciembre, predice el ensayo nuevo con RMSE de 0.41 °C (nominal: 4.41 °C). No se reajusta. Error propio corregido: un NaN en la primera muestra habría pasado el criterio sin avisar |
| 01:23 | La persona enfrió la planta con el ventilador: T1 = 27.97 °C |
| 01:24–01:43 | **F4 superada.** Primer control real (prealimentado), ensayo completo de 1178 s. Error medio: −0.18 °C a +5 °C, −0.29 °C a +2 °C y 0.63 °C tras la perturbación, que no corrige por no tener acción integral |
| 01:51 | La persona enfrió la planta: T1 = 26.61 °C |
| 01:51–02:10 | **F5 superada.** Integral en la planta: errores medios de 0.03 °C a +5 °C, −0.01 °C a +2 °C y −0.05 °C tras la perturbación; sobrepaso de 0.17 °C; u máx. de 40 % en el control |
| 02:11 | **F6: se elige el integral.** Ante la misma perturbación, su IAE es 37.7 °C·s contra 127.3 °C·s del prealimentado. A cambio, mueve más la potencia (0.46 % contra 0.08 % entre muestras) y tarda 11 s más en asentarse |
