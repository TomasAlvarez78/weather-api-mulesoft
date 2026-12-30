# Design — WEATHER-5

## Context

`get-health-flow` tiene un listener y un `set-payload` JSON inline (`src/main/mule/health.xml:9-12`). La aplicación no usa APIkit: cada flujo tiene su propio listener sobre `httpListenerConfig` (`src/main/mule/global.xml:11-13`). Motivación y alcance: ver `proposal.md`.

## Goals / Non-Goals

**Goals:** agregar el recurso con el mismo patrón que `get-health-flow` y probarlo por HTTP con un test que no dependa de la velocidad del equipo.

**Non-Goals:** compartir lógica entre los dos flujos de health; agregar manejo de errores, loggers o un test de error (P2, decidida en el gate 3: ver `proposal.md`).

## Decisions

### D1. Flujo nuevo en `health.xml`
`get-health-time-flow`, con listener `GET /api/health/time` sobre `httpListenerConfig` y `allowedMethods="GET"` (https://docs.mulesoft.com/http-connector/latest/http-listener-ref). El path de `/api/health` no tiene comodines, así que no captura el nuevo.

El flujo nuevo y sus componentes llevan `doc:name` descriptivo, y `health.xml` declara el namespace `doc` como `src/main/mule/weather.xml:3` (P3, decidida en el gate 3). `get-health-flow` no se toca, pero la línea del namespace lo desplaza de `health.xml:9-12` a `10-13`: la tarea 3.1 actualiza las citas del README.

*Alternativa descartada:* agregar `time` a `/api/health`. Cambiaría un endpoint que no se debe modificar.

### D2. Cálculo y formato de `time`
```
now() as String {format: "yyyy-MM-dd'T'HH:mm:ss.SSSxxx"}
```

- **Zona horaria**: `now()` delega en `ZonedDateTime.now()` de Java (https://docs.mulesoft.com/dataweave/latest/dw-core-functions-now), que usa la zona por defecto de la JVM (https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/time/ZonedDateTime.html).
- **Formato**: los formatos de DataWeave se basan en `java.time.format` (https://docs.mulesoft.com/dataweave/latest/dataweave-types). `SSS` escribe siempre 3 decimales y trunca el resto. `xxx` escribe el desfase con dos puntos y, a diferencia de `XXX`, no usa `Z` cuando es cero (https://docs.oracle.com/en/java/javase/17/docs/api/java.base/java/time/format/DateTimeFormatter.html). MuleSoft documenta los dos patrones en https://docs.mulesoft.com/dataweave/latest/dataweave-cookbook-format-dates.
- **Comprobado** en Java 17.0.11, fuera de Mule: `-03:00` en la zona local, `+00:00` con `TZ=UTC` y `.000` cuando no hay fracción. Dentro del runtime Mule, el test comprobó el formato y el desfase en la zona local (tarea 2.2, `munit-log-03.txt`) y con `TZ=UTC` (tarea 2.3, `munit-log-05.txt`).
- **Excepción a una regla**: `.claude/rules/dataweave.md` pide no depender de la zona del servidor. Acá esa zona es justamente el dato pedido.

*Alternativa descartada:* `now()` sin formato. La precisión depende de la JVM y del sistema operativo, así que no garantiza 3 decimales.

La expresión es corta y queda inline, como en `get-health-flow`.

### D3. Un test por HTTP con ventana de tiempo
El test `get-health-time-flow-happy-path-test` llama al listener real con el patrón de `src/test/munit/weather-test-suite.xml:15-43`: `munit:enable-flow-sources` (https://docs.mulesoft.com/munit/latest/enable-flow-sources-concept) y un `http:request` propio de la suite.

- **Formato**: `time` se compara como texto con `\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}[+-]\d{2}:\d{2}`, que rechaza `Z`.
- **Hora actual**: el test guarda la hora antes y después de la llamada, y exige `antes - 1 s ≤ time ≤ después + 1 s`. Una ejecución lenta ensancha la ventana en lugar de hacer fallar el test. El segundo de margen cubre el truncado a milisegundos y ajustes menores del reloj.
- **Zona**: el desfase de `time` debe ser igual al de `now()` en el test, que corre en la misma JVM. Hace falta porque la comparación anterior es entre instantes y aceptaría la hora correcta expresada en otra zona.

*Alternativa descartada:* comparar con una tolerancia fija después de la respuesta. Obliga a elegir entre un margen amplio y un test frágil.

### D4. Verificación de `+00:00`
Se corre la suite de health una segunda vez con `TZ=UTC` (P1, decidida en el gate 3). Es una prueba puntual, sin tests nuevos ni cambios en `pom.xml`. El mismo test exige entonces un desfase cero escrito como número.

El test pasa en cualquier zona, así que la corrida sólo vale si se comprueba que la JVM de MUnit estaba en UTC. La tarea 2.3 indica cómo. Comprobado: esa JVM hereda `TZ`; `jcmd` leyó `user.timezone=UTC` en ella durante la corrida (`aux/timezone-probe/jcmd-utc.txt`).

## Risks / Trade-offs

- [En un entorno que ya está en UTC, el test no distingue la zona de la JVM de un UTC fijo] → la corrida local, en `-03:00`, sí lo distingue.
- [Una corrida de una sola suite puede no llegar al 80 % de cobertura y terminar con error] → se evalúa el resultado de la suite; la cobertura se mide en la suite completa.
- [La hora depende del reloj y de la zona del servidor] → es lo que se pidió informar.
- [`+00:00` se verifica en una corrida puntual, no en cada build] → aceptado en el gate 3 (P1).
