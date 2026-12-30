# Diagnosis — WEATHER-5

> Fase 2, modo `diagnose` (full), sólo lectura · Base: `develop` (`3cf2657`) · Carril: feature
> Confianza: `[verificado]` visto en el código o ejecutado · `[inferido]` · `[confirmar]`
> Actualizado el 2026-12-30, después del gate 3, con las decisiones P1, P2 y P3.

## Conclusión

El cambio es viable como está diseñado y el carril **feature** (1.1.1 → 1.2.0) es correcto. Se agrega un flujo a `src/main/mule/health.xml` sin tocar los existentes. No hay bloqueantes ni contradicciones de fondo con el código.

La expresión de `design.md` D2 se ejecutó con el motor DataWeave 2.9.19, el mismo del runtime de tests 4.9.24, y da el formato pedido, incluido `+00:00` en UTC. El test pasa en cualquier zona, así que la corrida con `TZ=UTC` sólo vale si se demuestra que la JVM de MUnit estaba en UTC (R1). Se demostró en la tarea 2.3.

## Cómo funciona hoy

- **Entrada**: cada flujo tiene su propio listener sobre `httpListenerConfig`, en `0.0.0.0:${http.port}` (`src/main/mule/global.xml:11-13`; puerto 8081 en `src/main/resources/properties/app-config.yaml:5`). No hay APIkit ni spec RAML/OAS. `[verificado]`
- **`GET /api/health`**: `get-health-flow` tiene un listener y un `set-payload` JSON inline con `status`, `app` y `version` (`src/main/mule/health.xml:9-12`). No llama a otros sistemas. `[verificado]`
- **Errores**: `get-health-flow` no tiene handler, `http:error-response` ni loggers, y la aplicación no define un handler global (ERR-001, preexistente, `README.md:293`). Una falla respondería con el comportamiento por defecto del runtime. `[verificado]` en el código, `[inferido]` en la respuesta.
- **Hora**: el único uso de `now()` en respuestas es el `timestamp` de los errores, convertido a UTC y escrito con `Z` (`src/main/resources/dwl/error-response.dwl:8`). El campo `time` nuevo usa otro formato a propósito. `[verificado]`

## Colisiones de path

No hay. `[verificado]` en el código y la documentación; falta verlo con los dos listeners activos.

| Listener | Path |
|---|---|
| `src/main/mule/health.xml:10` | `/api/health` |
| `src/main/mule/weather.xml:13` | `/api/weather/current` |
| `src/main/mule/forecast.xml:13` | `/api/weather/forecast` |
| nuevo | `/api/health/time` |

Todos son estáticos, sin `*` ni `{param}`, y un path estático exige coincidencia exacta (https://docs.mulesoft.com/http-connector/latest/http-listener-ref, "Configure Paths"). El test MUnit no lo prueba, porque sólo levanta el listener del flujo nuevo. Lo prueba la carpeta "Health" de Postman contra la aplicación completa, en UAT.

## Impacto por archivo

| Archivo | Cambio | Impacto |
|---|---|---|
| `src/main/mule/health.xml` | Namespace `doc` y flujo nuevo después de `get-health-flow` | `get-health-flow` no cambia, pero la línea del namespace lo desplaza a 10-13. Las citas a `health.xml:9-12` en `README.md:39` y `README.md:128` se actualizan en la tarea 3.1. |
| `src/test/munit/health-test-suite.xml` | Namespace `http`, `request-config` y un test | `get-health-returns-up` (líneas 12-20) no cambia. El nombre del `request-config` debe ser distinto de `weatherTestRequestConfig` y `forecastTestRequestConfig`. |
| `postman/weather-api.postman_collection.json` | Un request en "Health" (líneas 23-35) | El test de Content-Type de la colección (líneas 10-20) también se aplica al nuevo. |
| `README.md` | Documentación | Además del recurso y el flujo: "tres recursos" (línea 8), tabla de interfaz (línea 39), total de tests (línea 227) e historial. |
| `pom.xml:6`, `app-config.yaml:3` | 1.2.0 | `/api/health` pasará a informar `version: "1.2.0"`. Es el efecto normal del release, no un cambio del endpoint. |

- **Sin cambios**: `global.xml`, `weather.xml`, `forecast.xml`, los `.dwl`, properties, dependencias y `mule-artifact.json`.
- **Suites**: 50 → 51 tests (40 forecast, 9 weather, 2 health).
- **Cobertura**: el flujo nuevo tiene un solo procesador, que el caso feliz ejecuta. Se espera 100 %, con 38 de 38 procesadores (hoy 37, según el reporte de WEATHER-3), sobre un mínimo de 80 % (`pom.xml:43`) y de 90 % para flujos modificados (`.mule-agents/project-profile.json`). No hace falta otro test por cobertura. `[inferido]`
- **Consumidores**: es un recurso nuevo; ningún contrato existente cambia.

## Carril

`feature` corresponde a una capacidad nueva compatible. No es `fix` (no corrige nada) ni `breaking` (no cambia recursos existentes).

## Factibilidad del diseño

Ejecutado fuera del repositorio con DataWeave 2.9.19 y Java 17.0.11, en la zona local y con `TZ=UTC`:

| Punto | Resultado |
|---|---|
| Expresión de D2 en zona local | `2026-12-30T14:24:52.595-03:00` |
| La misma con `TZ=UTC` | `2026-12-30T17:24:53.574+00:00` |
| Cálculo por ejecución | Dos ejecuciones del mismo script compilado dieron horas distintas |
| 3 decimales fijos | `.000` sin fracción; `.123999` se trunca a `.123` |
| Regex de D3 | Acepta el formato y rechaza `Z` |
| Ventana de D3 | Acepta la hora actual y rechaza una corrida 5 s hacia adelante |
| Desfase igual al de `now()` | Verdadero en ambas zonas |

Comprobado después de punta a punta en Mule, en la zona local (tarea 2.2, `munit-log-03.txt`) y con `TZ=UTC` (tarea 2.3, `munit-log-05.txt` y `aux/timezone-probe/jcmd-utc.txt`).

## Riesgos

| # | Riesgo | Mitigación |
|---|---|---|
| R1 | Si la JVM de MUnit no hereda `TZ`, el test pasa igual en `-03:00` y parece probar UTC. El `user.timezone` del reporte surefire no sirve como prueba: esas propiedades son de la JVM de Maven (su `sun.java.command` es el lanzador de Maven). Los timestamps del log tampoco: salen siempre con `Z`. | En la tarea 2.3, consultar la JVM de MUnit mientras corre, por ejemplo con `jcmd <pid> VM.system_properties`, y guardar la zona en la evidencia. Probado con procesos Java 17 sueltos: con `TZ=UTC` muestra `user.timezone=UTC`, pero sólo después de que el proceso usa la zona; antes, la propiedad no aparece. |
| R2 | Una corrida de una sola suite no llega al 80 % de cobertura. | Usar `-Dmunit.test=...` con `run-budgeted.mjs`, que ignora la falla si es sólo de cobertura. |
| R3 | El test usa el puerto 8081 fijo, como las otras suites que llaman por HTTP. Falla si está ocupado. | No tener la aplicación levantada durante los tests. |
| R4 | Un salto del reloj de más de 1 s durante la llamada haría fallar el test. | Muy improbable; se acepta. |
| R5 | `+00:00` queda verificado en una corrida puntual, no en cada build. | Aceptado en el gate 3 (P1). |

## Reglas del equipo

| Regla | Situación |
|---|---|
| Loggers de inicio y fin con `correlationId` (`.claude/rules/mule-flows.md:25`) | **En tensión.** `weather.xml:20,37` y `forecast.xml:20,48` la cumplen; `get-health-flow` no. En una señal de vida, que se consulta seguido, suman dos líneas de log por llamada. Decidido en el gate 3 (P2): no se agregan. |
| Test de camino feliz y de error por flujo (`.claude/rules/munit.md:12`) | **En tensión** con el pedido de un solo test. Además, el flujo no tiene entradas, sistemas externos ni `flow-ref`, y `set-payload` no está entre lo que la regla propone mockear (`munit.md:19`): forzar un error exigiría cambiar producción sólo para el test. Decidido en el gate 3 (P2): no se agrega. |
| Cada escenario con al menos un test (`munit.md:12`; `scenarioCoverage: required` en el perfil) | El escenario "JVM en UTC" se cubre con la segunda corrida del mismo test (P1). |
| Escenarios de error en la spec (`.claude/rules/openspec.md:11`) | No hay ninguno: el recurso no recibe datos ni depende de otros sistemas. |
| No depender de la zona del servidor (`.claude/rules/dataweave.md:13`) | Excepción justificada en D2: esa zona es el dato pedido. |
| `doc:name` descriptivo (`mule-flows.md:16`) | `health.xml` no lo usa ni declara el namespace `doc`. Decidido en el gate 3 (P3): se usa sólo en el flujo nuevo y sus componentes. |
| DataWeave inline de hasta ~5 líneas, `kebab-case`, configuraciones sólo en `global.xml` (`mule-flows.md:11,15,31`) | Se cumplen. |

## Diferencias con los artefactos

Ninguna cambia el alcance. Las tres primeras se corrigieron después del gate 3; la cuarta sigue pendiente.

1. `design.md` D3 citaba `weather-test-suite.xml:15-46`; el ejemplo termina en la línea 43.
2. La tarea 2.3 pedía confirmar la zona de la JVM de MUnit sin decir cómo.
3. La tarea 3.1 no mencionaba "tres recursos" (`README.md:8`).
4. La descripción de la colección de Postman (línea 4) enumera endpoints y tampoco menciona `/forecast`. La tarea 1.2 no la incluye.

## Opciones

- **A (recomendada)**: flujo nuevo en `health.xml`, según `design.md`. Riesgo bajo.
- **B**: la opción A con loggers y test de error. Cumple las dos reglas en tensión, pero se aparta del pedido y obliga a cambiar el flujo sólo para poder probar un error.
- **C**: agregar `time` a `/api/health`. Descartada: modifica un endpoint que no se debe tocar.

tomas aprobó la opción A en el gate 3 (2026-12-30).

## Preguntas del gate 3

Resueltas por tomas el 2026-12-30, con los defaults propuestos. P1 y P2 vienen de la fase 1; P3 (`doc:name` en el flujo nuevo) surgió en este diagnóstico. Las decisiones están en `proposal.md`. No quedan preguntas abiertas.

## Smoke de toolchain

No se corrió Maven: el orquestador informó una línea base del mismo día sobre `3cf2657` (`mvn -o clean package`, BUILD SUCCESS, 50 de 50 tests, cobertura 100 %). `toolchain-resolver` terminó sin problemas: Java 17.0.11, Maven 3.9.15, Node 24.22.3, OpenSpec 2.4.1.
