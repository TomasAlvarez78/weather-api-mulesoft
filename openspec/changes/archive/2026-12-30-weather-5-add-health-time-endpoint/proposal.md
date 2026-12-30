# Proposal — WEATHER-5: señal de vida con la hora de la JVM

> Ticket: **WEATHER-5** · Carril: **feature** (1.1.1 → 1.2.0) · Rama base: `develop` (`3cf2657`) · Rama de trabajo: `WEATHER-5/add-health-time-endpoint`
> Solicitado por: tomas · Fase 1 (proposal).

## Why

Necesidad, en palabras del pedido: *"agregar GET /api/health/time, una señal de vida como /api/health que además informe la hora de la JVM"*.

Hoy `GET /api/health` responde `status`, `app` y `version` (`src/main/mule/health.xml:9-12`). Ningún endpoint informa la hora de la JVM en su propia zona horaria.

## What Changes

- Nuevo recurso `GET /api/health/time`, que responde 200 en JSON:

  ```json
  { "status": "UP", "time": "2026-12-30T15:04:05.123-03:00" }
  ```

- `time` es la hora actual de la JVM, en su zona horaria: ISO-8601, siempre con 3 decimales en los segundos y con desfase horario. Se calcula en cada llamada.
- Un test MUnit para el caso feliz.
- El request nuevo en la colección de Postman.
- README funcional actualizado y versión 1.2.0.

### Fuera de alcance

- Modificar `GET /api/health` u otros endpoints. `/api/health` no tiene spec propia en `openspec/specs/` y este change no la crea.
- Agregar o actualizar dependencias.
- Agregar más tests. Si la cobertura exigiera otro, se avisa a tomas antes de agregarlo.
- Resolver ERR-001 y CFG-001, hallazgos anteriores a este ticket (`README.md:293`).

## Capabilities

### New Capabilities
- `health-time`: señal de vida que informa la hora actual de la JVM.

### Modified Capabilities
Ninguna.

## Impact

- **Código**: `src/main/mule/health.xml` (un flujo nuevo). El listener usa la configuración existente `httpListenerConfig` (`src/main/mule/global.xml:11-13`).
- **Tests**: `src/test/munit/health-test-suite.xml`. La suite completa pasa de 50 a 51 tests.
- **Otros archivos**: `postman/weather-api.postman_collection.json`, `README.md`, `pom.xml` y `src/main/resources/properties/app-config.yaml` (en estos dos, sólo la versión).
- **Sistemas externos, properties y dependencias**: sin cambios.
- **Consumidores**: el cambio sólo agrega un recurso. La respuesta expone la hora y el desfase horario del servidor, como se pidió.

## Decisiones de tomas (2026-12-30)

Antes de la fase 1:

- Con la JVM en UTC, el desfase se escribe `+00:00`, nunca `Z`.
- El request nuevo se agrega a la colección de Postman.

En el gate 3:

| # | Tema | Decisión |
|---|---|---|
| P1 | Cómo se verifica `+00:00`, si el único test corre en la zona de la JVM que ejecuta el build | Repetir la suite de health con `TZ=UTC` y comprobar que la JVM de MUnit realmente esté en UTC. Es una prueba puntual, sin tests nuevos ni cambios en `pom.xml`. |
| P2 | Reglas del equipo que piden loggers de inicio y fin (`.claude/rules/mule-flows.md`) y un test de error por flujo (`.claude/rules/munit.md`) | No se aplican en este flujo: queda simple como `get-health-flow` y con un solo test. |
| P3 | `doc:name` en el flujo nuevo, aunque `get-health-flow` no lo tenga | Sí, sólo en el flujo nuevo y sus componentes, más el namespace `doc` en `health.xml`. `get-health-flow` no se toca. |

## Preguntas abiertas

Ninguna.
