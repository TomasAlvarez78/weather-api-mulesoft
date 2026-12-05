# Design — WEATHER-1: endpoint de clima actual

> Borrador de fase 1, ajustado en fase 2 según `diagnosis.md` y actualizado con las decisiones del **gate 3** (ver sección "Decisiones (gate 3, tomas, 2026-12-04)") y con las decisiones de tomas posteriores a la fase 5 (sección "Decisiones posteriores a la fase 5") y durante la fase 6 (sección "Decisiones durante la fase 6") y tras el rechazo de la fase 7 (sección "Decisiones durante la fase 7"). Motivación: ver `proposal.md`. Estado y citas de línea de `src/**` y `pom.xml` actualizados al árbol de trabajo del 2026-12-05, después de aplicar las tareas 3.8, 4.9 y 5.2 y de ejecutar la 4.10 (`.mule-agents/runs/weather-1-add-current-weather-endpoint/munit-log-24.txt`: 10/10 tests, cobertura 100 %); las de `diagnosis.md` refieren a `develop`.

## Context

- La app expone un único flujo: `get-health-flow` con `http:listener` sobre `/api/health` y `allowedMethods="GET"` (`src/main/mule/health.xml:9-10`), que arma la respuesta con una expresión DataWeave inline.
- El listener global `httpListenerConfig` escucha en `0.0.0.0:${http.port}` (`src/main/mule/global.xml:11-13`); `http.port` = `8081` (`src/main/resources/properties/app-config.yaml:5`). Las properties se cargan desde `properties/app-config.yaml` (`src/main/mule/global.xml:9`).
- No hay `error-handler` global ni `<configuration defaultErrorHandler-ref>` (`src/main/mule/global.xml:1-14`) [verificado].
- No hay spec de API (RAML/OAS) ni dependencia de APIkit (`pom.xml:52-73`) [verificado].
- No existen `src/main/resources/api/`, `src/main/resources/dwl/` ni `src/main/resources/mock/`; `README.md:1-4` existe y sólo documenta health [verificado] (ver `diagnosis.md` §2).
- No hay property específica de categoría de log; `app.name` = `weather-api` existe en `app-config.yaml:2` [verificado] y se usa como `category` (Q10).
- MUnit 3.4.0 en la rama base (subido a 3.7.5 en fase 6, decisión P6-1, D5) con cobertura mínima de aplicación 80 % y `failBuild` (`pom.xml:15,41-46`); el perfil exige 90 % en flujos cambiados (`.mule-agents/project-profile.json`, `munit.coverage.changedFlows`). Los tests existentes invocan el flujo con `flow-ref` (`src/test/munit/health-test-suite.xml:14`).

## Goals / Non-Goals

**Goals:**
- Recurso `GET /api/weather/current` coherente con el estilo actual del proyecto, sin dependencias nuevas.
- Dataset mock separado de la lógica, fácil de ampliar con más ciudades.
- Errores de entrada con status HTTP y cuerpo JSON controlados, cubiertos por MUnit.

**Non-Goals:**
- Escenarios de error de sistemas externos (caída, timeout): no aplican porque no hay sistema externo.
- Error handler global para toda la app (Q6).

## Decisions

### D1. Listener simple vs APIkit (Q5) — decidido: listener simple
- **Elegida**: nuevo flujo con `http:listener config-ref="httpListenerConfig" path="/api/weather/current" allowedMethods="GET"`, igual que `health.xml:9`.
- **Alternativa descartada en el gate 3**: APIkit con spec RAML/OAS en `src/main/resources/api/` (skill `apikit-patterns`). Ventaja: contrato formal y validación del query param por el router. Costo: dependencia `mule-apikit-module` (gate de dependencias), router y error handler APIkit que también deberían envolver `/api/health` o convivir con él.
- **Motivo**: el pedido es un único recurso con datos mock; el listener simple no agrega dependencias ni cambia `health`.

### D2. Ubicación del dataset mock — archivo JSON en recursos
- **Elegida**: `src/main/resources/mock/current-weather.json`, objeto indexado por nombre de ciudad normalizado (minúsculas), leído con DataWeave desde el classpath con `readUrl("classpath://mock/current-weather.json", "application/json")` (`src/main/resources/dwl/get-current-weather.dwl:4`; https://docs.mulesoft.com/dataweave/latest/dw-core-functions-readurl) [verificado: tests de caso feliz en verde, `.mule-agents/runs/weather-1-add-current-weather-endpoint/munit-log-24.txt:218`].
- La normalización de `city` y la búsqueda van en `src/main/resources/dwl/get-current-weather.dwl`, y el cuerpo de error en `src/main/resources/dwl/error-response.dwl` (regla `DW-001`, `.claude/rules/mule-flows.md:31`; `.claude/rules/dataweave.md:10`) [agregado en fase 2].
- **Sub-flow de búsqueda (decisión P6-4, fase 6)**: el `ee:transform` que aplica `dwl/get-current-weather.dwl` (antes inline en `get-current-weather-flow`) se extrajo al `sub-flow` `find-current-weather-sub-flow` (`src/main/mule/weather.xml:77-83`), invocado con `flow-ref` desde `get-current-weather-flow` (`src/main/mule/weather.xml:29`). Motivo: MUnit no permite `mock-when` sobre `ee:transform`, y el escenario 500 necesita un procesador mockeable en el camino de la consulta; el intento previo sobre el `logger` "Log fin" también fue rechazado por el runtime ("Mocking of such elements is not allowed", `.mule-agents/runs/weather-1-add-current-weather-endpoint/munit-diag-log-16.txt:117`). El comportamiento no cambia: el error del `sub-flow` se propaga al `error-handler` de `get-current-weather-flow`. Nombre del `sub-flow` resuelto en fase 4 [verificado]. Tarea 3.7 (hecha).
- **Alternativas**: (a) valores inline en el flujo, como `health.xml:10` — más simple pero mezcla datos con lógica; (b) properties en `app-config.yaml` — no es configuración por entorno, no corresponde.

### D3. Validación y errores (Q3, Q4, Q6, Q9) — decidido: handler local con `on-error-propagate`
- `city` ausente/vacía/sólo espacios → `raise-error type="APP:CITY_REQUIRED"`; ciudad no encontrada → `raise-error type="APP:CITY_NOT_FOUND"` (namespace propio `APP`, skill `mule-error-handling`).
- `error-handler` del flujo con `on-error-propagate` por tipo, que fija el status (400 / 404) en la respuesta de error del listener y arma el cuerpo con `dwl/error-response.dwl` `{ code, message, correlationId, timestamp }` sin `error.detailedDescription` (regla `ERR-003`). `timestamp` en ISO-8601 UTC (p. ej. `2026-12-04T15:30:00Z`), con formato y zona explícitos en el DataWeave (`.claude/rules/dataweave.md:13`; decisión del gate 3). **Precisión (decisión P6-3, fase 6)**: segundos, sin fracciones de segundo, sufijo `Z`, formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, en `dwl/error-response.dwl` y `dwl/internal-error-response.dwl`. Antes la salida traía microsegundos por la precedencia de `as` sobre `>>` (el formato se aplicaba al literal `"UTC"`); corregido con paréntesis, `(now() >> "UTC") as String {format: "yyyy-MM-dd'T'HH:mm:ss'Z'"}` (`src/main/resources/dwl/error-response.dwl:8`, `src/main/resources/dwl/internal-error-response.dwl:8`) [verificado: aserciones de `timestamp` en verde, `.mule-agents/runs/weather-1-add-current-weather-endpoint/munit-log-24.txt:218`]. Tareas 2.3 y 2.4 (hechas). El mecanismo exacto para fijar el status (`http:error-response` con `statusCode` desde una variable) según https://docs.mulesoft.com/http-connector/latest/http-listener-ref quedó como `statusCode="#[vars.httpStatus default 500]"` en `src/main/mule/weather.xml:14-17` [verificado: tests 400/404/500 en verde, `munit-log-24.txt:218`].
- La normalización de `city` (trim + minúsculas) se hace en `dwl/get-current-weather.dwl` antes de buscar en el dataset.
- **Testabilidad (Q9, decidido: opción A)**: con `on-error-propagate` y `flow-ref` el test sólo puede declarar `expectedErrorType` y no ve status ni cuerpo. Por eso los tests MUnit llaman al listener con `http:request` a `localhost:${http.port}` (configuración de request declarada sólo en la suite de test) y validan status, `Content-Type` y cuerpo. **Alternativa B descartada en el gate 3** (`on-error-continue` + `vars.httpStatus` + tests con `flow-ref`). Detalle y riesgos en `diagnosis.md` §6.
- **Error no previsto (decisión P5-1)**: un `on-error-propagate` catch-all (sin `type`), último del `error-handler`, fija 500 y arma el cuerpo con `dwl/internal-error-response.dwl` `{ code: "INTERNAL_ERROR", message fijo, correlationId, timestamp }`, sin `error.description` ni `error.detailedDescription` (`src/main/mule/weather.xml:63-73`; `src/main/resources/dwl/internal-error-response.dwl:4-9`). Test: `get-current-weather-flow-unexpected-error-test` (`src/test/munit/weather-test-suite.xml`), que según la decisión P6-4 provoca el error con `mock-when processor="mule:flow-ref"` sobre el `flow-ref` a `find-current-weather-sub-flow` (D2) (tarea 4.7; sintaxis según https://docs.mulesoft.com/munit/latest/mock-event-processor) [verificado: test en verde, `munit-log-24.txt:218`; excepción REV-MUNIT-MOCK-001 aprobada por tomas en `.mule-agents/governance/WEATHER-1.json`].
- **Test de `city` ausente (corrección de fase 6)**: `get-current-weather-flow-city-missing-test` invoca el listener **sin** el query param `city` (`src/test/munit/weather-test-suite.xml:97-101`); antes enviaba `city=""` y duplicaba el escenario de `city` vacía. Tarea 4.8 (hecha).
- **Test de `city` vacía (corrección de fase 7, P7-1)**: al aplicar la tarea 4.8, `get-current-weather-flow-city-empty-test` también había quedado sin query param, idéntico a `city-missing-test`, y el escenario "Parámetro city vacío" quedaba sin test 1:1 (REV7-001). Corregido: invoca `GET /api/weather/current?city=` con `<http:query-params>#[{city: ""}]</http:query-params>` (`src/test/munit/weather-test-suite.xml:119`) y pasa (`munit-log-24.txt:142,218`). El código cubre el caso (`isBlank`, `src/main/mule/weather.xml:24`). Tarea 4.9 (hecha).

### D4. Logging (Q10) — decidido: `category` = `app.name`
- Logger al inicio y al fin de `get-current-weather-flow` con `correlationId` y `category` (`.claude/rules/mule-flows.md:25-27`); sin payload en `INFO`. `category` = `${app.name}`, la property existente (`app-config.yaml:2`); sin properties nuevas (decisión del gate 3).
- Cada `on-error-propagate` del `error-handler` (400, 404, 500) tiene su logger de fin con `correlationId` y `category` = `${app.name}`, sin payload (regla `LOG-FIN-001`; `src/main/mule/weather.xml:49,60,71`).
- Los `ee:set-variable` (`src/main/mule/weather.xml:45,46,56,57,67,68`) y el `ee:set-payload` (`src/main/mule/weather.xml:80`) llevan `doc:name` descriptivo, sólo como atributo y sin cambio de comportamiento (REV-DOCNAME-001, P7-1); aceptado por el runtime (`munit-log-24.txt:341`). Tarea 3.8 (hecha).

### D5. Runtime de ejecución de MUnit (decisión P5-2) — opción (b)
- `pom.xml`: property `munit.runtime.version` = `4.9.24` (`pom.xml:16`) y `<runtimeVersion>${munit.runtime.version}</runtimeVersion>` en `munit-maven-plugin` (`pom.xml:40`), sólo para ejecutar MUnit con el runtime EE 4.9.24 disponible localmente. `app.runtime` (`pom.xml:13`) y `minMuleVersion` (`mule-artifact.json:2`) siguen en `4.9.0`: la versión mínima declarada de la app no cambia.
- **Versión de MUnit (decisión P6-1, fase 6)**: `munit.version` pasa de `3.4.0` a `3.7.5` (`pom.xml:15`; usada por `munit-maven-plugin`, `munit-runner` y `munit-tools`, `pom.xml:31,62,69`). Motivo: MUnit 3.4.0 arrastra plexus-utils 4.0.0 sin `Automatic-Module-Name`, lo que produce `ResolutionException` de módulos al ejecutar con el runtime 4.9.24; 3.7.5 fija plexus-utils 4.1.0, que además evita GHSA-6fmv-xxpf-w3cw (CVE-2025-67030) de plexus-utils 4.0.0. Compatibilidad según https://docs.mulesoft.com/release-notes/munit/munit-3.7.5-release-notes: Mule 4.9.x requiere ≥ 4.9.9 (se ejecuta con 4.9.24), Java 17, Maven 3.9.0–3.9.15.
- **Versión de mule-maven-plugin (decisión P6-2, fase 6)**: `mule.maven.plugin.version` pasa de `4.3.1` a `4.10.3` (`pom.xml:14`; usada por `mule-maven-plugin`, `pom.xml:25`). Motivo: MUnit 3.7.5 (P6-1) trae `mule-sdk-api` 1.x con `JavaVersion.JAVA_21`, y mule-maven-plugin 4.3.1 falla en `process-classes` con `EnumConstantNotPresentException: org.mule.sdk.api.meta.JavaVersion.JAVA_21` (`.mule-agents/runs/weather-1-add-current-weather-endpoint/package-log-08.txt:49`); con 4.10.3 el package offline pasa (`package-diag-410-log-09.txt:105`, ejecutado con `-Dmule.maven.plugin.version=4.10.3`). Compatibilidad según https://docs.mulesoft.com/release-notes/mule-maven-plugin/mule-maven-plugin-4.10.3-release-notes: Mule 4.3+, Java 8/11/17/21, Maven 3.9.0–3.9.15. A diferencia de P5-2 y P6-1, **este cambio sí afecta el empaquetado del artefacto desplegable** (genera el `.jar` y su `mule-artifact.json`). Estado: aplicado en `pom.xml:14` (tarea 4.6); `mvn -o package -DskipTests` sin override en verde (`.mule-agents/runs/weather-1-add-current-weather-endpoint/build-log-19.txt`). Durante `process-classes`, mmp 4.10.3 valida la app con "Mule Runtime version 4.13.0" (`build-log-19.txt:28`), distinto de 4.9.24 (MUnit) y de 4.9.0 (declarado).

## Risks / Trade-offs

- [Se elige listener simple y luego se necesita un contrato publicado] → migración a APIkit con un change nuevo; la spec `current-weather` ya define el contrato de comportamiento.
- [Cobertura MUnit < 90 % en el flujo nuevo] → un test por escenario de la spec, incluidas las ramas de error.
- [Q9 opción A: config `http:request` sólo de test y conteo de cobertura vía listener] → validar en fase 4/6; si no cumple, pasar a la opción B con aprobación.
- [Sin `error-handler` global (`ERR-001`) y host literal `0.0.0.0` (`CFG-001`, `src/main/mule/global.xml:12`), ambos preexistentes] → fuera de alcance; se recomienda un ticket aparte (decisión P5-3).
- [MUnit con runtime EE 4.9.24 (D5)] → los tests sólo son reproducibles en entornos con el runtime EE 4.9.24 disponible localmente; el build en otro entorno puede fallar al resolverlo.
- [Baseline de dependencias] → `munit.runtime.version` = `4.9.24` proviene de un baseline de ejemplo, aceptado por tomas sólo para este ticket; no constituye el baseline del equipo.
- [Tests ejecutados con 4.9.24 y app declarada en 4.9.0] → los tests no prueban sobre el runtime mínimo declarado.
- [MUnit 3.7.5 (P6-1) distinto del baseline de ejemplo (munit 3.4.0)] → desvío aceptado por tomas para este ticket; el baseline del equipo debería actualizarse o registrar la excepción.
- [MUnit 3.7.5 exige Mule 4.9.x ≥ 4.9.9] → no se pueden ejecutar los tests con `munit.runtime.version` < 4.9.9 (p. ej. con el `app.runtime` 4.9.0); depende de mantener `munit.runtime.version` = `4.9.24` (D5).
- [MUnit 3.7.5 soporta Maven 3.9.0–3.9.15] → un entorno con Maven fuera de ese rango puede fallar; la toolchain local usa Maven 3.9.15.
- [mule-maven-plugin 4.10.3 (P6-2) cambia el empaquetado del artefacto desplegable] → el `mule-artifact.json` generado puede exportar recursos distintos que con 4.3.1; revisado en fase 7 (REV7-003, `.mule-agents/runs/weather-1-add-current-weather-endpoint/mulesoft-evidence-reviewer.md`): el `mule-artifact.json` declara 33 `exportedResources`, entre ellas `dw/test/*`, `MunitTools.dwl` y la stdlib DW, que no están en el jar; el jar no empaqueta código ni librerías de test. Que el runtime 4.9.x ignore esas entradas es `[inferido]`; aceptación pendiente en el gate 8 y smoke de despliegue sobre 4.9.x recomendado antes o durante UAT.
- [mule-maven-plugin 4.10.3 distinto del baseline de ejemplo (mmp 4.3.1)] → desvío aceptado por tomas para este ticket; se recomienda un ticket aparte para alinear el baseline del equipo (runtime, MUnit, mmp).
- [mule-maven-plugin 4.10.3 soporta Maven 3.9.0–3.9.15] → mismo rango que MUnit 3.7.5; la toolchain local usa Maven 3.9.15.
- [Sólo verificado con override `-D`] → resuelto: aplicada la tarea 4.6, el package sin override pasa (`build-log-19.txt`).

## Decisiones (gate 3, tomas, 2026-12-04)

- **Q1–Q8**: se aceptan las opciones por defecto de `proposal.md` (listener simple, dataset JSON sólo con Almafuerte, Córdoba, 400 `CITY_REQUIRED`, 404 `CITY_NOT_FOUND`, handler local, normalización trim + minúsculas).
- **Q9**: opción **A** — `on-error-propagate`; MUnit invoca el listener con un `http:request` de test y verifica status y cuerpo (D3).
- **Q10**: `category` de los loggers = property existente `app.name`; sin properties nuevas (D4).
- **`timestamp`** del cuerpo de error: ISO-8601 en UTC (p. ej. `2026-12-04T15:30:00Z`) (D3).

## Decisiones posteriores a la fase 5 (tomas, 2026-12-04)

- **P5-1**: se incorpora el error inesperado — HTTP 500 `INTERNAL_ERROR`, mensaje fijo sin detalle interno, `correlationId`, `timestamp` ISO-8601 UTC, `application/json` (D3), con logger de fin en los handlers de error (D4, `LOG-FIN-001`).
- **P5-2**: cambio de dependencias opción **(b)** — `munit.runtime.version` = `4.9.24` sólo para MUnit; `app.runtime` y `minMuleVersion` en `4.9.0` (D5). Baseline de ejemplo aceptado por tomas para este ticket.
- **P5-3**: `ERR-001` y `CFG-001` preexistentes quedan fuera de alcance; ticket aparte recomendado.

## Decisiones durante la fase 6 (tomas, 2026-12-04)

- **P6-1**: `munit.version` `3.4.0` → `3.7.5` en `pom.xml:15` (D5), por la `ResolutionException` de plexus-utils 4.0.0 con el runtime 4.9.24 y por GHSA-6fmv-xxpf-w3cw (CVE-2025-67030). Desvío del baseline de ejemplo aceptado por tomas. Tarea 4.5.
- **P6-2**: `mule.maven.plugin.version` `4.3.1` → `4.10.3` en `pom.xml:14` (D5), porque mule-maven-plugin 4.3.1 falla en `process-classes` con `EnumConstantNotPresentException` (`JavaVersion.JAVA_21`) al usar MUnit 3.7.5; con 4.10.3 el package offline pasa. Afecta el empaquetado del artefacto desplegable; revisión de `exportedResources` (`dw/test/*`, `MunitTools.dwl`) en fase 7 `[confirmar]`. Desvío del baseline de ejemplo aceptado por tomas. Tarea 4.6. (Revisión de `exportedResources` hecha en fase 7: REV7-003, pendiente de aceptación en el gate 8.)
- **P6-3** (fase 6 rechazada, vuelta a fase 4): `timestamp` de los cuerpos de error 400/404/500 con precisión de segundos, sin fracciones y sufijo `Z` (`yyyy-MM-dd'T'HH:mm:ss'Z'`, p. ej. `2026-12-04T15:30:00Z`), consistente con el ejemplo del gate 3; entonces salía con microsegundos. Aclarado en la spec, sin requisitos nuevos (D3). Tareas 2.3 y 2.4.
- **P6-4**: la búsqueda en el dataset mock se extrae a un `sub-flow` invocado con `flow-ref` desde `get-current-weather-flow` (`src/main/mule/weather.xml`), para poder ejercitar el escenario 500 en MUnit (no se permite `mock-when` sobre `ee:transform`); el test `unexpected-error` mockea ese `flow-ref` para lanzar un error (D2, D3). Tareas 3.7 y 4.7.
- **Corrección de test**: `get-current-weather-flow-city-missing-test` invoca sin el query param `city` (entonces enviaba `city=""`) (D3). Tarea 4.8.

## Decisiones durante la fase 7 (tomas, 2026-12-05)

Registradas en `.mule-agents/governance/WEATHER-1.json` (`gates[phase=7]`, rechazada, vuelta a fase 4).

- **P7-1**: se corrige el bloqueante y los recomendados de la revisión de evidencias (`.mule-agents/runs/weather-1-add-current-weather-endpoint/mulesoft-evidence-reviewer.md`), sin requisitos nuevos ni cambio de comportamiento: REV7-001, `city-empty-test` envía `?city=` (D3, tarea 4.9); REV7-002, fila 500 `INTERNAL_ERROR` en el README (tarea 5.2); REV-DOCNAME-001, `doc:name` en `ee:set-variable`/`ee:set-payload` de `weather.xml` (D4, tarea 3.8); REV7-004/005, textos de estado y citas de línea de este change actualizados (`diagnosis.md` no cambia: sus citas refieren a `develop`). Después, `mvn -o test` completo (tarea 4.10) y nuevas fases 5, 6 y 7 para renovar las evidencias.
- **Pendiente para el gate 8**: aceptación de REV7-003 (`exportedResources` sin archivo en el jar, D5) y de los minors REV-TEST-HOST-001, REV-BASELINE-001 y REV-RUNTIME-SPLIT-001.

## Migration Plan

No aplica migración de datos. Rollback: revertir el flujo, el dataset, los `.dwl`, la suite MUnit, la sección del README nuevos, la property/configuración `munit.runtime.version` `munit.version` (a `3.4.0`) y `mule.maven.plugin.version` (a `4.3.1`) del `pom.xml`. Nota: volver a mmp 4.3.1 sin volver también a MUnit 3.4.0 rompe el package (P6-2), por lo que ambas versiones se revierten juntas; `health` no se toca.
