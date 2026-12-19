# Plan de trabajo

El objetivo es controlar la temperatura T1 de un TCLab real con un controlador robusto, diseñado a partir del modelo térmico de tres estados. El trabajo avanza por fases, y cada una termina solo cuando cumple un criterio medible. Los criterios se fijaron el 19 de diciembre de 2026, antes de los ensayos de control, para que el resultado no influyera en la vara con que se mide.

## Fases

### F0. Arnés y comprobación de la planta
Se preparan las reglas de trabajo, el acceso al hardware y las protecciones. Antes de calentar, se lee T1 con potencia cero.
**Termina cuando:** las protecciones pasan todas sus pruebas, la lectura de T1 tiene una desviación menor de 0.5 °C, el apagado se confirma y el ciclo de cómputo dura menos de la mitad del período de muestreo.

### F1. Ajuste del modelo
Se ajustan cinco parámetros del modelo de tres estados, el máximo que permite la guía, con mediciones previas de la planta.
**Termina cuando:** el error (RMSE) es menor de 1 °C en ensayos que el ajuste no usó.

### F2. Validación del modelo en la planta
Se aplica una secuencia nueva de escalones de potencia y se compara la respuesta con la predicción del modelo.
**Termina cuando:** el RMSE es menor de 1 °C sin usar ese ensayo en el ajuste. Si no se cumple, se reajusta con él y se valida con los datos previos.

### F3. Análisis y diseño
Se linealiza y discretiza el modelo, se comprueban la controlabilidad y la observabilidad, y se diseñan el observador de Luenberger y los dos controladores: prealimentado y con acción integral.
**Termina cuando:** la sensibilidad máxima Ms no pasa de 1.6, el lazo es estable en 500 plantas simuladas con parámetros variados ±25 % y la potencia se mantiene entre 0 y 50 %.

### F4. Controlador prealimentado en la planta
**Termina cuando:** se completa el protocolo de ensayo y se reporta el error estacionario, sea cual sea.

### F5. Controlador integral en la planta
**Termina cuando:** con el mismo protocolo, el error medio de los últimos 60 s de cada tramo es menor de 0.5 °C, el sobrepaso es menor de 2 °C y la potencia no supera el 50 %.

### F6. Comparación y elección
**Termina cuando:** se elige un controlador con métricas medidas en la planta, no simuladas.

### F7. Perturbación real
Con el controlador elegido, la persona perturba la planta con un ventilador manual.
**Termina cuando:** T1 vuelve a menos de 1 °C de la referencia con el ventilador encendido, siempre que la potencia no llegue a su tope.

**F7b. Ráfagas fuertes con potencia hasta 70 %.** Nicolás autorizó subir el tope solo para esta prueba (escenario `ventilador70`); el corte a 70 °C se mantiene. Escrito antes del ensayo:

- *Se cumple si:* T1 vuelve a ±1 °C de la referencia con el ventilador encendido, siempre que la potencia no llegue al 70 %; y, al retirarlo, queda a ±0.5 °C en menos de 180 s sin llegar al corte.
- *Predicción:* con las ganancias medidas en las ráfagas anteriores, sostener la referencia pediría cerca del 82 % a 25 cm en velocidad baja y del 70 % a 45 cm en velocidad alta. La primera debería saturar y caer menos que antes; la segunda queda en el límite. La simulación espera un sobrepaso mayor al retirar el ventilador, de hasta 7 °C.

**F7c. Perturbación suave.** Soplo suave cerca del transistor, con el límite de 50 % de la guía (escenario `soplo`). Escrito antes del ensayo:

- *Se cumple si:* mientras se sopla, T1 vuelve a ±1 °C de la referencia sin que la potencia se quede en el 50 %; y, al terminar, queda a ±0.5 °C en menos de 180 s.

### F8. Informe y publicación
**Termina cuando:** el informe está completo y otra persona puede repetir el trabajo siguiendo el `README.md`.

## Protocolo de los ensayos de control

Los dos controladores siguen el mismo protocolo, siempre desde la planta fría:

1. Calentar al 45 % para acercarse rápido al punto de operación.
2. Mantener el 20 % hasta que T1 se estabilice y medir ahí la temperatura de equilibrio.
3. Cerrar el lazo. La referencia sube 5 °C a los 30 s y pasa a +2 °C a los 300 s.
4. A los 540 s, restar 5 % a la potencia sin informar al controlador.
5. Terminar a los 780 s y apagar.

Entre un ensayo y otro, la persona enfría el transistor con el ventilador para que todos partan de una condición parecida.
