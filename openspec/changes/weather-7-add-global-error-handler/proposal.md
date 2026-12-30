# Proposal — WEATHER-7: manejo de errores global

> Ticket: **WEATHER-7** · Carril: **fix** (1.2.0 → 1.2.1) · Rama base: `develop` (`c6c4cf4`) · Rama de trabajo: `WEATHER-7/add-global-error-handler`
> Solicitado por: tomas · Fase 1 (proposal).

## Why

Necesidad, en palabras del pedido: *"agregar un manejo de errores global (hallazgo ERR-001)"*.

La aplicación no define `defaultErrorHandler-ref` (`src/main/mule/global.xml`). Los dos flujos de `src/main/mule/health.xml:10-19` no tienen error handler propio ni `http:error-response`. Por eso, ante un error no previsto, el cliente recibe la respuesta por defecto del listener y no el formato de error de la API.

## What Changes

- Ante un error no previsto, `GET /api/health` y `GET /api/health/time` responden 500 en JSON, con el mismo cuerpo que ya usan los demás endpoints y sin detalles internos:

  ```json
  {
    "code": "INTERNAL_ERROR",
    "message": "Unexpected error processing the request",
    "correlationId": "…",
    "timestamp": "2026-12-30T18:04:05Z"
  }
  ```

- La aplicación tiene un error handler global, que registra el error con `correlationId`.
- Los dos listeners de health devuelven el cuerpo que prepara ese handler. El handler solo no alcanza (ver Riesgos).
- Dos tests MUnit de error, uno por flujo de health.
- README funcional actualizado y versión 1.2.1.

### Fuera de alcance

- Las respuestas exitosas de todos los endpoints.
- `weather.xml` y `forecast.xml`: ya tienen handlers propios con catch-all de 500. No se refactorizan.
- CFG-001 (host `0.0.0.0`), rutas inexistentes, métodos no permitidos y dependencias.
- Postman: no se agregan requests, porque el error no se puede provocar desde afuera.
- Más tests que los dos pedidos. Si hiciera falta otro, se avisa a tomas antes de agregarlo.

## Capabilities

### New Capabilities
- `health`: respuesta de `GET /api/health` ante un error no previsto. Este endpoint no tenía spec; su respuesta exitosa sigue sin especificar (P2).

### Modified Capabilities
- `health-time`: se agrega la respuesta ante un error no previsto. Los requisitos existentes no cambian.

## Impact

- **Código**: `src/main/mule/global.xml` y `src/main/mule/health.xml`. Se reutiliza `src/main/resources/dwl/internal-error-response.dwl` sin cambios.
- **Tests**: `src/test/munit/health-test-suite.xml`. La suite completa pasa de 51 a 53 tests.
- **Otros archivos**: `README.md`, `pom.xml` y `src/main/resources/properties/app-config.yaml` (en estos dos, sólo la versión).
- **Sistemas externos, properties y dependencias**: sin cambios.
- **Consumidores**: cambia el cuerpo del 500 de los dos endpoints de health. `/api/health` pasará a informar `version: "1.2.1"`, efecto normal del release.

### Riesgos

- **Corrección a medias**: con sólo el handler global, el chequeo ERR-001 quedaría en verde, pero el cliente no recibiría el JSON de error. Los dos listeners necesitan `http:error-response`, y los tests lo comprueban por HTTP.
- **Carril**: si alguien depende de la respuesta 500 actual de health, hay que revisar si `fix` corresponde (P3).

## Preguntas abiertas

Para el gate 3. Las respuestas se registran en `diagnosis.md` y `design.md`; si se aceptan los defaults, este archivo no cambia.

| # | Pregunta | Default propuesto |
|---|---|---|
| P1 | ¿Cómo se fuerza el error en los tests? Los flujos de health no tienen `flow-ref` ni conector, que es lo que `.claude/rules/munit.md` pide mockear. | Mockear `set-payload` para que devuelva `MULE:EXPRESSION`, sin tocar producción. La fase 2 comprueba si funciona, en una copia fuera del repositorio. Si no funciona, la alternativa es extraer un sub-flow, sólo con el OK de tomas. |
| P2 | ¿Dónde se especifica el error de cada endpoint? | En `health-time`, un requisito nuevo. Para `/api/health`, una spec nueva `health` sólo con el requisito de error. |
| P3 | ¿Alguien depende de la respuesta 500 actual de health? | No se conoce ningún consumidor que dependa de ella [confirmar]. Se mantiene el carril `fix`. |
