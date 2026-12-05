# Proposal — WEATHER-1: endpoint de clima actual

> Ticket: **WEATHER-1** · Change: `weather-1-add-current-weather-endpoint` · Carril: **feature** · Rama base: `develop`
> Solicitado por: tomas

## Why

Necesidad, en palabras del pedido: *"agregar un endpoint `GET /api/weather/current?city=<ciudad>` que devuelva el clima actual en JSON, con datos mockeados dentro de la app (temperatura en °C; los valores pueden ser cualquiera), sin APIs externas. Ciudad de ejemplo para el mock: Almafuerte, Córdoba."*

En `develop` la aplicación sólo expone `GET /api/health` (`src/main/mule/health.xml:9-10`); no hay ningún recurso de clima. El cambio agrega el primer recurso funcional de la API, con datos fijos en la propia aplicación.

## What Changes

- Nuevo recurso HTTP `GET /api/weather/current` con query param `city`, servido por el listener global existente `httpListenerConfig` (`src/main/mule/global.xml:11-13`, puerto `${http.port}` = `8081` en `src/main/resources/properties/app-config.yaml:5`).
- Respuesta JSON con el clima actual **mockeado** para la ciudad pedida; temperatura en grados Celsius.
- Dataset mock empaquetado en la aplicación con al menos la ciudad **Almafuerte, Córdoba**.
- Respuestas de error para `city` ausente/vacía (HTTP 400) y para ciudad desconocida (HTTP 404), con cuerpo JSON de error común y `timestamp` ISO-8601 en UTC con precisión de segundos, sin fracciones (decidido en el gate 3; precisión aclarada en P6-3; ver Decisiones).
- Respuesta HTTP 500 `INTERNAL_ERROR` con mensaje fijo, sin detalle interno, ante errores no previstos (decidido tras la fase 5; ver Decisiones posteriores a la fase 5).
- Tests MUnit para cada escenario de la spec y documentación funcional del endpoint.

No hay cambios incompatibles: `GET /api/health` no se modifica.

## Capabilities

### New Capabilities
- `current-weather`: consulta del clima actual por ciudad (contrato del recurso `GET /api/weather/current`, formato de respuesta y errores de entrada).

### Modified Capabilities
- (ninguna) — no hay specs principales en `openspec/specs/`; `health` no cambia.

## Alcance

- Recurso `GET /api/weather/current?city=<ciudad>`.
- Datos mock locales (sin llamadas a sistemas externos).
- Validación de `city` y manejo de errores del propio recurso.
- MUnit y documentación funcional del recurso.

## Fuera de alcance

- Integración con cualquier proveedor real de clima (APIs externas, credenciales, conectores HTTP request).
- Pronóstico, históricos, otras unidades (°F/K) o internacionalización de textos.
- Cambios a `GET /api/health` y a la configuración del listener (`host`, `port`).
- Un `error-handler` global para toda la aplicación (regla `ERR-001`); decidido en el gate 3 (Q6): handler local, global en un ticket aparte.
- Hallazgos preexistentes de la revisión estática `ERR-001` (sin `defaultErrorHandler-ref`) y `CFG-001` (host literal `0.0.0.0` en `src/main/mule/global.xml:12`): no los introduce este change; **se recomienda tratarlos en un ticket aparte** (decisión de tomas, 2026-12-04).
- Autenticación, rate limiting, políticas de API Manager, despliegue.
- Cambios de versión (`pom.xml` / `app-config.yaml`), commits y tags: corresponden a otras fases. (Excepciones aprobadas: la property `munit.runtime.version` del plugin de MUnit, ver Decisiones posteriores a la fase 5, `munit.version` 3.7.5 y `mule.maven.plugin.version` 4.10.3, ver Decisiones durante la fase 6; no cambian la versión de la app ni su runtime, pero mmp 4.10.3 sí afecta el empaquetado del artefacto.)

## Sistemas afectados

- **Consumidor**: cliente HTTP de la API, no identificado; no condiciona la implementación (Q8, gate 3).
- **Origen de datos**: dataset mock dentro de la aplicación. No hay sistemas destino ni externos.
- **Aplicación**: `weather-api` (Mule 4.9.0, `pom.xml:13`; HTTP connector 1.10.4, `pom.xml:17`).

## Carril propuesto

**feature** (coincide con el registrado en `.mule-agents/governance/WEATHER-1.json`). Motivo: agrega un recurso nuevo al contrato de la API sin alterar el comportamiento existente; no es `breaking` porque ningún consumidor actual se ve afectado. En el gate 3 se eligió listener simple (Q5), por lo que no se agregan dependencias.

## Impact

- Código nuevo: flujo Mule del recurso, archivo de datos mock, suite MUnit (ver `tasks.md`).
- Sin cambios en `global.xml`, `health.xml` ni en properties: Q5 = listener simple y Q10 = property existente `app.name` (`src/main/resources/properties/app-config.yaml:2`).
- Dependencias: ninguna en la aplicación (listener simple, Q5). En el build, `munit-maven-plugin` ejecuta MUnit con el runtime EE 4.9.24 (`munit.runtime.version`); `app.runtime` y `minMuleVersion` siguen en 4.9.0 (decisión 2 posterior a la fase 5). `munit.version` sube de 3.4.0 a 3.7.5 (`pom.xml:15`; MUnit plugin, runner y tools) por incompatibilidad de plexus-utils 4.0.0 con el runtime 4.9.24 y por GHSA-6fmv-xxpf-w3cw / CVE-2025-67030; difiere del baseline de ejemplo, aceptado por tomas (decisión P6-1). `mule.maven.plugin.version` sube de 4.3.1 a 4.10.3 (`pom.xml:14`) porque mmp 4.3.1 no soporta el `mule-sdk-api` que trae MUnit 3.7.5 (`EnumConstantNotPresentException` en `process-classes`); **este cambio afecta el empaquetado del artefacto desplegable**; la revisión de `exportedResources` del `mule-artifact.json` generado se hizo en fase 7 (REV7-003: declara `dw/test/*`, `MunitTools.dwl` y la stdlib DW sin que estén en el jar) y su aceptación queda para el gate 8; difiere del baseline de ejemplo, aceptado por tomas (decisión P6-2).
- Baseline del equipo: P5-2, P6-1 y P6-2 se apartan del baseline de dependencias de ejemplo (runtime de MUnit, MUnit, mule-maven-plugin). **Se recomienda un ticket aparte para alinear el baseline del equipo** (runtime / MUnit / mmp) o registrar formalmente las excepciones; no forma parte de este change.
- Documentación: ampliar el README existente (`README.md:1-4`, que en `develop` sólo documenta `GET /api/health`). Corregido en fase 2: fase 1 indicaba que no existía.

## Decisiones (gate 3, tomas, 2026-12-04)

Aprobadas en el gate 3 (registro en `.mule-agents/governance/WEATHER-1.json`, `gates[phase=3]`). Q1–Q8 se aceptan con la opción por defecto propuesta en fase 1; Q9 y Q10 y el formato de `timestamp` se resolvieron explícitamente.

| # | Pregunta | Decisión |
|---|---|---|
| Q1 | Forma exacta del JSON de respuesta | `{ "city": "Almafuerte", "region": "Córdoba", "country": "AR", "temperature": 22.5, "temperatureUnit": "C", "condition": "Soleado", "humidity": 45, "source": "mock" }` (valores ilustrativos; el pedido permite cualquiera). |
| Q2 | Qué valor de `city` identifica a la ciudad de ejemplo | Se acepta el nombre de ciudad `Almafuerte`, sin distinguir mayúsculas/minúsculas y sin espacios al inicio/fin. La forma compuesta `Almafuerte, Córdoba` no se reconoce (404). |
| Q3 | Comportamiento con `city` ausente o vacía (incluye sólo espacios) | HTTP **400**, cuerpo `{ "code": "CITY_REQUIRED", "message": "...", "correlationId": "...", "timestamp": "..." }` (plantilla de error de la skill `mule-error-handling`). |
| Q4 | Comportamiento con ciudad desconocida | HTTP **404**, cuerpo `{ "code": "CITY_NOT_FOUND", ... }` con el mismo formato de error. |
| Q5 | APIkit o listener HTTP simple | **Listener simple** con el `httpListenerConfig` existente, igual que `health.xml:9`; sin dependencias nuevas. |
| Q6 | ¿`error-handler` global (`ERR-001`) en este change? | No: handler local al flujo del recurso; el global se trata en un ticket aparte. |
| Q7 | Ciudades del mock | Sólo Almafuerte, Córdoba. |
| Q8 | Consumidor(es) del endpoint | Desconocido; no condiciona la implementación. |
| Q9 | Estrategia de error y de test | **Opción A**: `on-error-propagate`; los tests MUnit invocan el listener con un `http:request` de test y verifican status y cuerpo. |
| Q10 | Categoría de log de los loggers del flujo | La property existente `app.name` (`src/main/resources/properties/app-config.yaml:2`, valor `weather-api`); sin properties nuevas. |
| — | Formato de `timestamp` del cuerpo de error | ISO-8601 en UTC, p. ej. `2026-12-04T15:30:00Z`. |

## Decisiones posteriores a la fase 5 (tomas, 2026-12-04)

Tomadas tras la revisión estática (`.mule-agents/runs/weather-1-add-current-weather-endpoint/mulesoft-static-quality-reviewer.md`), con retorno a la fase 4.

| # | Tema | Decisión |
|---|---|---|
| P5-1 | Errores no previstos | Se incorpora el requisito "Responder un error genérico ante un error inesperado": HTTP **500**, `Content-Type: application/json`, cuerpo `{ "code": "INTERNAL_ERROR", "message": <texto fijo sin detalle interno ni `error.description`>, "correlationId", "timestamp" (ISO-8601 UTC) }`. Implementado con `on-error-propagate` catch-all y logger de fin en cada handler de error (`LOG-FIN-001`); tareas 3.5, 3.6 y 4.3. |
| P5-2 | Runtime de ejecución de MUnit | Cambio de dependencias aprobado, **opción (b)**: en `pom.xml`, property `munit.runtime.version` = `4.9.24` y `<runtimeVersion>${munit.runtime.version}</runtimeVersion>` en `munit-maven-plugin`, sólo para ejecutar MUnit con el runtime EE 4.9.24 local; `app.runtime` y `minMuleVersion` siguen en `4.9.0`. Tarea 4.4 (la aplica `mulesoft-dependency-auditor`). |
| P5-3 | `ERR-001` y `CFG-001` (preexistentes en `develop`) | Fuera de alcance de este change; se recomienda un ticket aparte. |

## Decisiones durante la fase 6 (tomas, 2026-12-04)

| # | Tema | Decisión |
|---|---|---|
| P6-1 | Versión de MUnit | `munit.version` `3.4.0` → `3.7.5` en `pom.xml:15`. Motivo: MUnit 3.4.0 trae plexus-utils 4.0.0 sin `Automatic-Module-Name` y produce `ResolutionException` de módulos con el runtime 4.9.24; 3.7.5 fija plexus-utils 4.1.0 y además evita GHSA-6fmv-xxpf-w3cw (CVE-2025-67030). Compatibilidad: https://docs.mulesoft.com/release-notes/munit/munit-3.7.5-release-notes (Mule 4.9.x ≥ 4.9.9, Java 17, Maven 3.9.0–3.9.15). Difiere del baseline de ejemplo (munit 3.4.0), aceptado por tomas. Sin requisitos nuevos. Tarea 4.5. |
| P6-2 | Versión de mule-maven-plugin | `mule.maven.plugin.version` `4.3.1` → `4.10.3` en `pom.xml:14`. Motivo: MUnit 3.7.5 (P6-1) trae `mule-sdk-api` 1.x con `JavaVersion.JAVA_21` y mmp 4.3.1 falla en `process-classes` con `EnumConstantNotPresentException`; con 4.10.3 el package offline pasa. Compatibilidad: https://docs.mulesoft.com/release-notes/mule-maven-plugin/mule-maven-plugin-4.10.3-release-notes (Mule 4.3+, Java 8/11/17/21, Maven 3.9.0–3.9.15). **Sí afecta el empaquetado del artefacto desplegable**; revisión de `exportedResources` `dw/test/*` y `MunitTools.dwl` en el `mule-artifact.json` generado: hecha en fase 7 (REV7-003), aceptación pendiente en el gate 8. Difiere del baseline de ejemplo (mmp 4.3.1), aceptado por tomas. Sin requisitos nuevos. Tarea 4.6. |
| P6-3 | Precisión de `timestamp` en los cuerpos de error | Tras el rechazo de la fase 6 (vuelta a fase 4): `timestamp` de los errores 400/404/500 en UTC con precisión de segundos, sin fracciones de segundo y sufijo `Z`, formato `yyyy-MM-dd'T'HH:mm:ss'Z'` (p. ej. `2026-12-04T15:30:00Z`); entonces salía con microsegundos (corregido). Aclaración en la spec (requisitos 400/404/500), consistente con el ejemplo aprobado en el gate 3; sin requisitos nuevos. Tareas 2.3 (`dwl/error-response.dwl`) y 2.4 (`dwl/internal-error-response.dwl`). |
| P6-4 | Testabilidad del escenario 500 | Como MUnit no permite `mock-when` sobre `ee:transform`, la búsqueda en el dataset mock se extrae a un `sub-flow` invocado con `flow-ref` desde `get-current-weather-flow` en `src/main/mule/weather.xml`; el test `get-current-weather-flow-unexpected-error-test` mockea ese `flow-ref` para lanzar un error. Sin cambio de comportamiento ni requisitos nuevos. Tareas 3.7 y 4.7. |
| — | Corrección de test (`city` ausente) | `get-current-weather-flow-city-missing-test` debe invocar sin el query param `city` (entonces enviaba `city=""`) en `src/test/munit/weather-test-suite.xml` (corregido). Sin requisitos nuevos. Tarea 4.8. |

## Decisiones durante la fase 7 (tomas, 2026-12-05)

Tomadas tras la revisión de evidencias (`.mule-agents/runs/weather-1-add-current-weather-endpoint/mulesoft-evidence-reviewer.md`); fase 7 rechazada con vuelta a la fase 4 (registro en `.mule-agents/governance/WEATHER-1.json`, `gates[phase=7]`).

| # | Tema | Decisión |
|---|---|---|
| P7-1 | Correcciones de la revisión de fase 7 | Se corrige el bloqueante y los recomendados, sin requisitos nuevos ni cambio de comportamiento: **REV7-001** (bloqueante) `get-current-weather-flow-city-empty-test` debe enviar `?city=` para cubrir 1:1 el escenario "Parámetro city vacío" (tarea 4.9); **REV7-002** fila 500 `INTERNAL_ERROR` en la tabla de errores del README (tarea 5.2, complementa 5.1); **REV-DOCNAME-001** `doc:name` descriptivo en `ee:set-variable` / `ee:set-payload` de `src/main/mule/weather.xml`, sólo atributos (tarea 3.8); **REV7-004/005** textos de estado y citas de línea actualizados en `proposal.md`, `design.md` y `tasks.md` (`diagnosis.md` no cambia: refiere a `develop`). Luego `mvn -o test` completo (tarea 4.10) y nuevas fases 5, 6 y 7. |

Pendiente para el gate 8 (tomas): aceptar o no REV7-003 (`exportedResources` del `mule-artifact.json` sin archivo en el jar; smoke de despliegue sobre runtime 4.9.x recomendado antes o durante UAT) y los minors REV-TEST-HOST-001, REV-BASELINE-001 y REV-RUNTIME-SPLIT-001.

Nota: no existen specs principales en `openspec/specs/` (el modo `bootstrap` de la skill `openspec-workflow` documentaría el `health` actual). No bloquea este change porque sólo agrega una capacidad nueva; se recomienda correr `bootstrap` para `health` fuera de este ticket.
