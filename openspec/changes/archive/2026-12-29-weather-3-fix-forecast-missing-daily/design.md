# Design — WEATHER-3

> Aprobado en el gate 3 (tomas, 2026-12-29).

## Context

Ver `diagnosis.md`. La falta de datos del backend se convierte en una lista vacía y no llega al manejo de errores.

## Goals / Non-Goals

- **Goals**: responder 500 `INTERNAL_ERROR` cuando el backend no trae pronóstico, sin alterar los pronósticos parciales (Q11, P3).
- **Non-Goals**: validar el esquema completo del backend (P7), cambiar 502/504 o el formato de error.

## Decisions

### D1. Validar antes de mapear (opción A del diagnóstico)
En `call-forecast-backend-sub-flow`, entre la llamada y el mapeo, un `choice` con `raise-error` de tipo `APP:INVALID_BACKEND_RESPONSE` (P4) y descripción fija, sin datos del backend. Lo resuelve el catch-all existente (`src/main/mule/forecast.xml:96`).

### D2. Condición de error, en un archivo DataWeave propio
Es error si no hay fechas (P1) **o** si para ninguna fecha `i` existe `min[i]` o `max[i]` no null (P2). Sin `daily`, no hay fechas.

La condición vive en `src/main/resources/dwl/has-forecast-data.dwl`, que devuelve un Boolean: `true` si al menos una fecha tiene mínima o máxima no null. Es la negación de la condición inline anterior:

```dataweave
%dw 2.0
output application/java
var daily = payload.daily
---
not isEmpty(
  (daily.time default [])
    map ((date, i) -> daily.temperature_2m_min[i] default daily.temperature_2m_max[i])
    filter ($ != null))
```

- Después de la llamada al backend, un `ee:set-variable` con `resource="dwl/has-forecast-data.dwl"` guarda el resultado en `vars.hasForecastData`. El `choice` lanza el error de D1 cuando es `false`. Es el mismo patrón que `find-forecast-city.dwl` con su `choice` (`src/main/mule/forecast.xml:40-44`, `:110-117`).
- El `ee:transform` sólo escribe la variable: el payload del backend llega sin cambios al mapeo.
- Compara con null, no por valor: 0 °C es válido.
- Mira sólo las posiciones que tienen fecha.
- Un cuerpo que no se puede interpretar (P6) falla al evaluar este archivo y llega al catch-all, igual que antes.

**Decisión (tomas, 2026-12-29, fase 5):** mover la condición de `src/main/mule/forecast.xml:130` a un `.dwl`, sin cambiar el comportamiento. Motivo: hallazgo menor DW-001 de la revisión de calidad; la regla del equipo pide llevar la lógica no trivial a archivos `.dwl`.

### D3. No modificar el mapeo
`default []` en `src/main/resources/dwl/get-weather-forecast-response.dwl:12` se conserva: quitarlo no corrige el defecto y es redundante con D1 (`diagnosis.md` §4).

## Risks / Trade-offs

- Consumidores que dependan de `days: []` → no existen (confirmado por tomas en el gate 3).
- Las temperaturas no numéricas siguen pasando con 200 → riesgo aceptado en el gate 3 (P7).
