# Bitácora

Este documento cuenta cómo se desarrolló el proyecto: qué pidió Nicolás, qué decidió el agente por su cuenta y qué ocurrió en cada etapa. Las horas son locales (UTC−5). La sesión empezó el 18 de diciembre de 2026 a las 23:44.

## Cómo intervino Nicolás

Nicolás no diseñó los controladores ni escribió el código del agente. Su papel fue definir el objetivo, corregir el rumbo cuando hizo falta y encargarse de lo que solo podía hacerse con las manos. Sus intervenciones se agrupan en cinco momentos.

### Preparar el material
Antes de plantear el proyecto, comprobó qué podía hacer el agente: le pidió leer una variable de su sesión de MATLAB, le preguntó cuál creía que era su objetivo y consultó si las guías del curso le servían en PDF o si convenía pasarlas a Markdown. Luego autorizó instalar lo necesario y convertirlas.

### Definir el encargo
Planteó el reto central: que el agente controlara el TCLab por sí mismo, con el modelo de **tres variables de estado**. Contó que un trabajo anterior con GitHub Copilot no lo había convencido, en parte porque se apoyaba demasiado en el modelo de un estado, y permitió usarlo solo como referencia.

Pidió empezar por construir el arnés del agente. Le dio libertad total dentro de lo que dicen las guías y se reservó la conexión del equipo. También exigió que quedara claro qué hizo el agente, que el informe recogiera los pasos, los tiempos y las instrucciones, y que cualquier persona pudiera repetir el trabajo desde GitHub.

### Corregir el método
Al ver los primeros archivos, hizo las correcciones que más influyeron en el resultado:

- **Trabajar alrededor del equilibrio.** Recordó que el modelo es linealizado: primero hay que llevar la planta a su punto de operación y solo después probar referencias y perturbaciones.
- **Probar en la planta real.** No aceptó que el trabajo se quedara en simulación.
- **Condensar el código.** Pidió reunir el análisis y el control en un archivo, con otro para la conexión. Después aclaró que podía haber funciones auxiliares, pero no un archivo por cada punto de la guía.
- **Buscar robustez.** Fijó como meta principal un controlador robusto, precedido de un análisis teórico, y sugirió apoyarse en las notas de clase del profesor Rivadeneira.
- **Usar solo el transistor 1**, porque el sensor del otro está dañado.

### Operar el equipo
Conectó la planta y su fuente, liberó el puerto serie y enfrió el transistor con un ventilador antes de cada ensayo de control. Preguntó por la duración de las pruebas, y aportó su propia observación de que la planta se estabiliza entre los 700 y los 900 s. Se ofreció además a perturbar la planta con el ventilador en la prueba final.

### Orientar el informe y la publicación
Pidió un informe nuevo, de una sola columna, que partiera del modelo de tres estados y citara su origen. Debía incluir el análisis teórico, los dos controladores, la elección del mejor, las decisiones propias del agente y las métricas de su autonomía. Pidió también que todas las simulaciones y su contraste con los datos reales aparecieran en el PDF con la mejor calidad posible. Autorizó publicar el repositorio e inició sesión en GitHub. Por último, revisó la redacción de este documento y del plan, y pidió mejorarla.

## Decisiones que tomó el agente

Ninguna de estas decisiones está en las guías.

**Sobre los ensayos**
1. Ejecutar cada ensayo en un proceso aparte, guardar cada muestra al instante y poder detenerlo con un archivo `PARAR`.
2. Apagar el calentador si T1 llega a 70 °C, si la lectura no es creíble, si la planta no responde o si se pierde la conexión.
3. Operar alrededor de u = 20 %, que deja margen hacia 0 y hacia el tope de 50 %.
4. Calentar primero al 45 % para llegar antes al equilibrio.
5. Medir la temperatura de equilibrio en cada ensayo, en lugar de confiar en la calculada.
6. Restar 5 % a la potencia como perturbación, idéntica para los dos controladores.

**Sobre el modelo**

7. Ajustar Ku, KQHS, KQA, KAHS y mH, con una penalización por alejarse de los valores de la guía.
8. Ajustar con tres ensayos previos y validar con los demás. Uno de ellos se usa solo hasta los 790 s, porque después T1 cae 11 °C sin que cambie la potencia.

**Sobre el diseño**

9. Muestrear cada 1 s y no cada 0.35 s, siguiendo las reglas de las notas de Rivadeneira y el tiempo de cómputo medido.
10. Corregir la ecuación del observador de la guía, que resta dos veces el mismo término.
11. Detener la integración cuando la potencia se satura.
12. Exigir Ms ≤ 1.6 y estabilidad en 500 plantas con parámetros variados ±25 %.
13. Descartar el primer controlador integral: seguía bien la referencia en la simulación nominal, pero era inestable en 161 de las 500 plantas.
14. Elegir los polos del integral definitivo con un barrido sujeto a esa cota de robustez.

## Desarrollo

### Construcción del arnés
El agente revisó el trabajo previo y encontró que el modelo de tres estados nunca se había ajustado a la planta. Escribió las reglas de trabajo, el código y sus protecciones, y conservó las mediciones anteriores como datos de ajuste.

### Modelo
Con cinco parámetros ajustados, el error en los ensayos de validación previos bajó de 2.1–4.1 °C a 0.3–1.0 °C. Después, entre la 01:03 y la 01:16, se aplicaron a la planta escalones de 30, 10, 35 y 20 %. El modelo predijo esa respuesta con un error de **0.41 °C**; con los valores de la guía habría sido de 4.41 °C. No hizo falta reajustarlo.

### Diseño
El modelo resultó controlable y observable. El análisis de robustez llevó a descartar el primer integral antes de usarlo en la planta. El definitivo tiene Ms = 1.55, un margen de fase de 48° y es estable en las 500 plantas simuladas.

### Control en la planta real
- **Prealimentado (01:24 a 01:43).** Siguió la referencia con errores de −0.18 y −0.29 °C, pero no corrigió la perturbación: T1 quedó 0.63 °C por debajo de la referencia.
- **Integral (01:51 a 02:10).** Redujo los errores a 0.03 y −0.01 °C y sí corrigió la perturbación, con un error final de −0.05 °C.

**Se eligió el integral.** Ante la misma perturbación acumuló un error (IAE) de 37.7 °C·s, frente a 127.3 °C·s del prealimentado. A cambio, mueve más la potencia y tarda 11 s más en asentarse.

### Perturbación con ventilador
Con el integral en marcha, Nicolás aplicó dos ráfagas con un ventilador portátil de 3 W y tres velocidades (batería de 3.7 V y 400 mAh; la etiqueta no indica las rpm). En la primera lo puso en velocidad baja y en vertical, a unos 25 cm, con las hélices paralelas a la placa y el aire directo sobre la cabeza del transistor. En la segunda lo puso en velocidad alta y desde un costado, a unos 45 cm (43 cm según la regla de la foto), con unos 30° de inclinación respecto al transistor.

Las dos ráfagas sacaron más calor del que el calentador puede dar con el tope de 50 %. La potencia se saturó y T1 cayó hasta 7.8 °C en la primera y 6.7 °C en la segunda. Nicolás preguntó por qué no se podía pasar del 50 %: es el límite que fija la guía para no dañar la planta, y se mantuvo.

Al retirar el ventilador, T1 volvió a menos de 0.5 °C de la referencia en 51 y 35 s, y quedó asentada en 74 y 70 s, con un sobrepaso máximo de 0.66 °C.

El criterio de la fase F7 **no se pudo evaluar**, porque solo aplicaba si la potencia no llegaba al tope. Quedan demostradas la recuperación y la acción del anti-windup, pero falta probar una ráfaga más suave, que el controlador sí pueda compensar.

También apareció un límite del observador: como el modelo no incluye el ventilador, las estimaciones de las temperaturas no medidas dejan de ser válidas durante las ráfagas.

### Prueba con tope de 70 %
Nicolás propuso subir el tope de potencia al 70 % solo para una prueba con ráfagas fuertes. El agente agregó el escenario `ventilador70`, que rechaza cualquier límite mayor, y dejó el corte en 70 °C.

El primer ensayo (02:51 a 03:12) terminó completo, pero en los datos no aparece ninguna ráfaga: T1 se mantuvo en la referencia y la potencia cerca del 20 % durante los 15 minutos. **No sirve para evaluar el criterio F7b**; solo muestra regulación sin perturbación. En ese momento quedó por repetir.

Se repitió entre las 04:58 y las 05:19, con los mismos montajes y avisos en tiempo real. Frente al tope de 50 %, T1 cayó menos (5.6 y 4.2 °C, contra 7.8 y 6.7 °C) y regresó antes, pero el sobrepaso subió a 2.6 y 2.9 °C y quedó asentada en 82 y 103 s.

Nicolás hizo notar el contraste entre los dos topes y los datos lo confirmaron: con 50 %, T1 siguió cayendo durante las ráfagas (0.7 °C/min); con 70 %, se revirtió la caída con el ventilador aún encendido (subió 0.6 y 0.4 °C/min).

La potencia volvió a saturarse, así que la primera parte del criterio F7b **no se pudo evaluar**. La segunda **se cumplió**: T1 quedó a ±0.5 °C en menos de 180 s, con un máximo de 49.3 °C. La predicción subestimó el enfriamiento y exageró el sobrepaso.

### Perturbación suave
Nicolás propuso una última prueba: soplar suavemente a 10–20 cm del transistor, con el tope de 50 %. Se hizo entre las 05:35 y las 05:56, con dos soplos de unos 90 s.

En el primero, T1 cayó 2.6 °C y volvió a menos de 1 °C de la referencia a los 62 s, aún soplando. En el segundo, más irregular, la caída no pasó de 1.2 °C y la potencia no llegó al tope, aunque T1 venía bajando de nuevo al terminar. Las dos veces quedó asentada en 53 s. El criterio F7c **se cumplió** en el primer soplo, pero la fuerza de un soplo no es constante y conviene repetirlo con una perturbación uniforme.

### Informe
El informe quedó escrito con los resultados medidos y su contraste con la simulación. La sesión sumaba 2 h 56 min al terminar el primer ensayo con ventilador, y 6 h 12 min al terminar el último.
