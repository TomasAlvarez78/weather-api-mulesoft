# Design — WEATHER-7

## Context

`weather.xml` y `forecast.xml` ya resuelven el 500 en dos partes: el handler del flujo prepara `vars.httpStatus` y `vars.errorBody` (`src/main/mule/weather.xml:63-73`), y el `http:error-response` del listener los envía (`src/main/mule/weather.xml:14-17`). Los flujos de `src/main/mule/health.xml` no tienen ninguna de las dos. Motivación y alcance: ver `proposal.md`.

## Goals / Non-Goals

**Goals:** que los dos endpoints de health devuelvan el 500 de la API, con el patrón que ya existe, y dejar un handler por defecto para los flujos que no tengan uno propio.

**Non-Goals:** cambiar respuestas exitosas; refactorizar `weather.xml` o `forecast.xml`; agregar loggers de inicio y fin a health.

## Decisions

### D1. Handler global en `global.xml`
- Namespace `ee`, con su `schemaLocation`, como en `src/main/mule/weather.xml:4,8`.
- `<configuration defaultErrorHandler-ref="global-error-handler"/>` (https://docs.mulesoft.com/mule-runtime/latest/global-settings-configuration).
- `<error-handler name="global-error-handler">` con un único `on-error-propagate` catch-all, copiado de `src/main/mule/weather.xml:63-73`: `vars.httpStatus` = 500 y `vars.errorBody` desde `dwl/internal-error-response.dwl`.
- Logger `ERROR` con `category="${app.name}"`, que informa status, `attributes.listenerPath` (con `default 'n/a'`, para flujos sin listener HTTP) y `correlationId`. No registra `error.description`. No se usa `flow.name`: dentro del handler global vale `global-error-handler`, no el flujo que falló (`diagnosis.md`, prueba 4). Aprobado por tomas en el gate 3 (P4, 2026-12-30).

Se usa `on-error-propagate` porque el flujo debe terminar en error para que el listener responda con `http:error-response` (https://docs.mulesoft.com/mule-runtime/latest/on-error-scope-concept).

El handler por defecto sólo se aplica a los flujos sin handler propio (https://docs.mulesoft.com/mule-runtime/latest/error-handling). Hoy son los dos de health; `weather.xml` y `forecast.xml` siguen usando el suyo.

### D2. `http:error-response` en los dos listeners de health
El mismo bloque de `src/main/mule/weather.xml:14-17` en `get-health-flow` y en `get-health-time-flow`: status, cuerpo y `Content-Type` (https://docs.mulesoft.com/http-connector/latest/http-listener-ref). Los `set-payload` no cambian.

*Alternativa descartada:* sólo el handler global. Prepara las variables, pero ningún listener las envía.

*Alternativa descartada:* un handler propio en cada flujo de health. Duplica el bloque y no resuelve ERR-001.

### D3. Dos tests por HTTP
En `src/test/munit/health-test-suite.xml`, uno por flujo, con el patrón de `src/test/munit/weather-test-suite.xml:202-232` y el `healthTestRequestConfig` existente (`health-test-suite.xml:16-18`). Llaman al listener real, así que fallan si falta cualquiera de las dos partes.

Cada uno comprueba: 500, `Content-Type` `application/json`, `code`, `message` exacto, `correlationId` no vacío, formato de `timestamp`, y que el cuerpo tenga sólo esos cuatro campos.

### D4. Cómo se fuerza el error (P1, resuelta)
Decisión: `mock-when` sobre `mule:set-payload` que devuelve `MULE:EXPRESSION`. `.claude/rules/munit.md` pide mockear un `flow-ref` o un conector, y health no tiene ninguno. `set-payload` no figura entre los procesadores que no se pueden mockear (`logger`, `ee:transform` y control de flujo), y la fase 2 comprobó que funciona en los dos flujos (`diagnosis.md`, prueba 2). Se aparta de la letra de esa regla: tomas lo aceptó en el gate 3 (2026-12-30) como excepción para los dos tests de error.

*Alternativa descartada:* extraer un sub-flow y mockear su `flow-ref`. Cambia producción sólo para poder probarla.

### D5. Specs (P2, resuelta)
Un requisito nuevo en `health-time` y una capability `health` sólo con el requisito de error. No se documenta la respuesta exitosa de `/api/health`, que está fuera de alcance. Aprobado por tomas en el gate 3 (2026-12-30).

## Risks / Trade-offs

- [Con sólo el handler global, ERR-001 quedaría en verde y el cliente no recibiría el JSON] → D2 es una tarea aparte y los tests lo comprueban por HTTP.
- [Un flujo HTTP futuro hereda el handler, pero no el `http:error-response`] → documentarlo en el README.
- [Alguien podría depender del 500 actual de health] → resuelto en el gate 3 (P3, 2026-12-30): tomas confirmó que nadie depende de él; se mantiene `fix`.
- [El 500 no se puede provocar en UAT] → lo cubren los tests; en UAT se comprueba que las respuestas exitosas no cambiaron.
