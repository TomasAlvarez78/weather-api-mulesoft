# Proposal — WEATHER-3: pronóstico sin datos del backend

> Ticket: **WEATHER-3** · Change: `weather-3-fix-forecast-missing-daily` · Carril: **fix** (bump patch, 1.1.0 → 1.1.1) · Rama base: `develop` · Rama de trabajo: `WEATHER-3/fix-forecast-missing-daily`
> Fases 1 y 2 (proposal y diagnóstico, ver `diagnosis.md`). Las preguntas P1–P7 se resolvieron en el **gate 3** (tomas, 2026-12-29): ver "Decisiones del gate 3". Gate 10 (UAT) aprobado sobre `v1.1.1-rc.1` (tomas, 2026-12-29).

## Why

Necesidad, en palabras del pedido: *"Cuando Open-Meteo responde 200 sin datos de pronóstico (sin "daily"), GET /api/weather/forecast devuelve 200 con days: []. Debería devolver 500 INTERNAL_ERROR, según la decisión Q10 de WEATHER-2. Causa probable: src/main/resources/dwl/get-weather-forecast-response.dwl:12. Q11 no cambia: si llegan menos días que los pedidos, se devuelven sin error. A decidir en el gate 3: daily.time vacío y fechas sin temperaturas."*

Hoy el consumidor no puede distinguir un pronóstico válido de una respuesta del backend que no se pudo interpretar.

## Situación actual

- El mapeo recorre `(daily.time default [])` (`src/main/resources/dwl/get-weather-forecast-response.dwl:12`): sin `daily`, la lista queda vacía y no se produce error, por lo que no actúa el catch-all que responde 500 (`src/main/mule/forecast.xml:96`). `[verificado]` en la fase 2 ejecutando el mapeo con el motor DataWeave; **no está reproducido de punta a punta** (lo hace el test 3.2).
- Q10 de WEATHER-2 incluye "respuesta del backend que no se puede mapear → 500 `INTERNAL_ERROR`" (`openspec/changes/archive/2026-12-07-weather-2-add-weather-forecast-endpoint/proposal.md:111`). Ese caso no quedó explícito en la spec vigente (`openspec/specs/weather-forecast/spec.md:152`).
- Q11 (mismo archivo, línea 112): con menos fechas que las pedidas o arrays de distinto largo se devuelven los días que trae `daily.time`, sin error. No tiene escenario en la spec vigente, y el requisito "Cantidad de días por defecto y límites" (`openspec/specs/weather-forecast/spec.md:25`) dice "pedir y devolver esa cantidad de días", lo que la contradice.

## What Changes

- Una respuesta 200 del backend sin `daily`, o con `daily: null`, pasa de 200 con `days: []` a **500 `INTERNAL_ERROR`** con el cuerpo de error fijo actual. Decidido en el pedido.
- Se precisa el requisito de cantidad de días: se **pide** la cantidad solicitada y se **devuelven** los días que informa el backend. Documenta Q11; no cambia el comportamiento.
- Una respuesta sin fechas (P1) también pasa de 200 con `days: []` a **500 `INTERNAL_ERROR`**.
- Una respuesta con fechas pero sin ninguna temperatura (P2) pasa de 200 con los días y `min`/`max` null a **500 `INTERNAL_ERROR`**.
- Si faltan sólo algunas temperaturas, se mantiene 200 con null (P3).
- Se documenta que un 200 que no es JSON da 500 `INTERNAL_ERROR` (P6). No cambia el comportamiento.

## Fuera de alcance

- `GET /api/weather/current` y `GET /api/health`.
- Dependencias, y los mapeos de errores del backend a 502 y 504.
- Reintentos ante una respuesta sin datos (Q12 de WEATHER-2: sin reintentos).
- Actualizar OpenSpec.

## Capabilities

### New Capabilities

Ninguna.

### Modified Capabilities

- `weather-forecast`: agrega el error ante una respuesta del backend sin datos de pronóstico y el tratamiento de datos incompletos; precisa "Cantidad de días por defecto y límites" según Q11.

## Decisiones del gate 3 (tomas, 2026-12-29)

Aprobados todos los defaults propuestos y la opción A de `diagnosis.md`.

| # | Tema | Decisión |
|---|---|---|
| P1 | `daily` presente, pero `daily.time` ausente, null o vacío | **500 `INTERNAL_ERROR`**. Q11 de WEATHER-2 aplica cuando el backend informa al menos una fecha. |
| P2 | Hay fechas, pero ningún día tiene mínima ni máxima | **500 `INTERNAL_ERROR`**, también con `days=1`. |
| P3 | Faltan sólo algunas temperaturas (null, o array más corto que `daily.time`) | **200** con null en los valores faltantes. |
| P4 | Tipo de error interno (no visible para el consumidor) | `APP:INVALID_BACKEND_RESPONSE`. |
| P5 | Tipo de error en el log | Sin cambios: el runtime ya lo registra (`diagnosis.md` §2). |
| P6 | Respuesta 200 que no es JSON | Un test de regresión: 500 `INTERNAL_ERROR`. Sin código adicional. |
| P7 | Temperaturas con valores no numéricos | No se validan: se devuelven tal cual con 200. **Riesgo aceptado.** |

- **Consumidores**: tomas confirmó que no existen consumidores que dependan de `days: []`. Se mantiene el carril `fix`. El caso de `min` y `max` null se confirmó en el gate 10.
- **Orden de la fase 4**: primero la corrección y después MUnit. El defecto se reproduce en una copia temporal del repositorio (ver `tasks.md`).

## Decisiones del gate 8 (tomas, 2026-12-29)

El ticket volvió a la fase 4 para agregar un test. El código de producción no cambia.

- **Test de sólo máximas** (EVR-W3-01): se agregan a la spec y a MUnit el escenario "Pronóstico con sólo temperaturas máximas", que responde 200 (P3).
- **Q11**: confirmada la redacción de la spec. Los días informados se devuelven sin error si al menos una fecha trae alguna temperatura.
- **Riesgos aceptados**:
  1. Una fecha null con temperatura da 200 con `date: null` (preexistente).
  2. Un 200 del backend con otro `Content-Type` no tiene test.
  3. El log del runtime puede incluir el comienzo de un cuerpo que no es JSON (preexistente). La respuesta al consumidor no lo incluye.
  4. Un consumidor podría reintentar ante el nuevo 500 y gastar cuota de Open-Meteo (aceptado al aprobar el gate 8).

## Gate 10: UAT validado (tomas, 2026-12-29)

- Aprobado sobre `v1.1.1-rc.1` (`37dd3aa`).
- **Consumidores**: tomas confirmó que ninguno depende tampoco de días con `min` y `max` null.

## Carril

**fix**: alinea el comportamiento con una decisión ya aprobada (Q10), sin recursos, parámetros ni códigos de error nuevos.

Efecto visible: dos respuestas que antes daban 200 ahora dan 500.

- Sin `daily` o sin fechas: antes, 200 con `days: []`.
- Con fechas pero sin ninguna temperatura (P2): antes, 200 con los días y `min`/`max` null.

Ningún consumidor depende de `days: []` (tomas, gate 3) ni de días con `min` y `max` null (tomas, gate 10).

## Impact

- Código: `src/main/mule/forecast.xml` y `src/main/resources/dwl/has-forecast-data.dwl` (nuevo, `design.md` D2). `src/main/resources/dwl/get-weather-forecast-response.dwl` no necesita cambios (`diagnosis.md` §4).
- Tests: `src/test/munit/forecast-test-suite.xml` y datos nuevos en `src/test/resources/forecast/`.
- Release (fase 9): `README.md`, `pom.xml` y `src/main/resources/properties/app-config.yaml`.
- Sistemas: Open-Meteo Forecast API, sin cambios en la llamada. Dependencias: ninguna.
