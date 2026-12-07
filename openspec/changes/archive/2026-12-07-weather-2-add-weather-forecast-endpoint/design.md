# Design — WEATHER-2: endpoint de pronóstico

> Fase 1 (borrador), ajustado en fase 2 con `diagnosis.md`. Las decisiones D1–D8 implementan los defaults de las preguntas Q1–Q16 de `proposal.md` y Q17–Q21 de `diagnosis.md` §10, **aprobados en el gate 3** (tomas, 2026-12-07): defaults Q1–Q12, Q14–Q18 y Q20 tal cual; Q13 aceptado con atribución CC-BY 4.0 en el README; Q19 según D6; Q21 se confirma antes del gate 9. Los nombres y textos marcados "[confirmar]" abajo quedaron aprobados con el valor propuesto. Riesgos aceptados en el gate 8 (tomas, 2026-12-07): ver Risks / Trade-offs.

## Context

- Motivación y alcance: ver `proposal.md` → Why / Alcance.
- Hoy (`develop`, `53bfcfd`): listener único `httpListenerConfig` en `0.0.0.0:${http.port}` (`src/main/mule/global.xml:11-13`); properties en `src/main/resources/properties/app-config.yaml:1-5` (`app.name`, `app.version`, `http.port`); sin `http:request-config`.
- Patrón existente a reutilizar (`src/main/mule/weather.xml:12-83`): listener con `http:error-response` que toma `vars.httpStatus` y `vars.errorBody` (`:14-17`); `raise-error` `APP:*` (`:25`, `:33`); `on-error-propagate` por tipo que fija status y cuerpo (`:41-62`); catch-all 500 con `dwl/internal-error-response.dwl` (`:63-73`); loggers de inicio/fin con `correlationId` y `category="${app.name}"` (`:20-21`, `:37-38`, `:49-50`); lógica mockeable detrás de `flow-ref` a un `sub-flow` (`:29`, `:77-83`).
- `dwl/error-response.dwl:5-6` usa `error.errorType.identifier` como `code` y `error.description` como `message`; sirve para `APP:CITY_REQUIRED`, `APP:CITY_NOT_FOUND` y `APP:INVALID_DAYS` (descripción propia del `raise-error`), **no** para errores `HTTP:*` (su descripción incluye datos de la request saliente).
- `dwl/get-current-weather.dwl:6` devuelve la entrada completa del dataset de `/current`: cualquier campo agregado a `mock/current-weather.json` aparecería en la respuesta de `/current` (motivo de D2).
- Backend: Open-Meteo Forecast API (https://open-meteo.com/en/docs); parámetros y forma de respuesta verificados en `proposal.md` → Verificación.
- Regla del equipo para MUnit (`.claude/rules/munit.md`): no se puede mockear `logger`, `ee:transform` ni control de flujo; para forzar errores se mockea un `flow-ref` o un conector (`http:request`).

## Goals / Non-Goals

**Goals:**
- Agregar `/forecast` sin modificar `weather.xml`, `health.xml` ni los DataWeave/datasets existentes.
- Aislar la llamada al backend en un procesador mockeable (`http:request`) para que todos los escenarios de la spec se prueben sin red.
- No exponer detalles del backend en las respuestas de error.

**Non-Goals:**
- Refactor para compartir la validación de `city` con `/current` (duplicación aceptada; ver D3).
- `error-handler` global, reintentos, caché.

## Decisions

### D1. Archivos y flujos (Q14)
- `src/main/mule/forecast.xml` (nuevo): flujo `get-weather-forecast-flow` con listener `httpListenerConfig`, `path="/api/weather/forecast"`, `allowedMethods="GET"` y el mismo `http:error-response` de `weather.xml:14-17`.
- Sub-flows: `find-forecast-city-sub-flow` (búsqueda en el dataset) y `call-forecast-backend-sub-flow` (`http:request` + mapeo), invocados con `flow-ref` para que el test de 500 pueda mockear un `flow-ref`.
- `src/main/mule/global.xml` (modificado): `http:request-config` `openMeteoRequestConfig` [nombre a confirmar] con `http:request-connection` `protocol`/`host`/`port` desde properties y `basePath` desde property.
- **Alternativa descartada**: agregar el flujo a `weather.xml` (mezcla dos recursos en un archivo ya cerrado por WEATHER-1 y aumenta el riesgo de regresión de `/current`).

### D2. Dataset de ciudades (Q4, Q5, Q6)
- `src/main/resources/mock/cities.json` (nuevo): `{ "almafuerte": { "city": "Almafuerte", "region": "Córdoba", "country": "AR", "latitude": -32.19227, "longitude": -64.25569, "timezone": "America/Argentina/Cordoba" } }`. Fuente de coordenadas y zona: Geocoding API de Open-Meteo, `id` 3866237 (ver `proposal.md` Q5).
- `region` = `"Córdoba"` y `country` = `"AR"` igual que `mock/current-weather.json:4-5`, para que ambos endpoints identifiquen la ciudad igual.
- **Alternativa descartada**: agregar `latitude`/`longitude` a `mock/current-weather.json` (cambia la respuesta de `/current`, `dwl/get-current-weather.dwl:6`).
- **Alternativa**: geocodificar en línea con la Geocoding API (otra dependencia externa; fuera de alcance).

### D3. Validación de entrada (Q1, Q2, Q3)
Orden en el flujo, todo antes de llamar al backend:
1. `isBlank(attributes.queryParams.city)` → `raise-error` `APP:CITY_REQUIRED` (mismo criterio que `weather.xml:24`).
2. Si `days` está presente: `trim`, debe cumplir `^[0-9]+$` y valor 1–7; si no → `raise-error` `APP:INVALID_DAYS`. Ausente → `vars.days = 3`.
3. Búsqueda en `mock/cities.json` con clave `lower(trim(city))` (como `get-current-weather.dwl:3`); vacío → `raise-error` `APP:CITY_NOT_FOUND`.
- Se duplica la validación de `city` en lugar de extraerla a un sub-flow común: extraerla obligaría a modificar `weather.xml` (fuera de alcance; posible ticket de refactor).
- `days` con presencia distinguible de ausencia: `attributes.queryParams.days` es `null` si falta y `""` si viene vacío [inferido; lo verifica el diagnóstico/test].

### D4. Llamada al backend (Q9, Q6, Q12, Q15)
- `http:request` `method="GET"` `path="/forecast"` (con `basePath` = `/v1` en la config) y query params `latitude`, `longitude`, `daily` = `"temperature_2m_max,temperature_2m_min,weather_code"`, `forecast_days` = `vars.days`, `timezone` = zona del dataset.
- `responseTimeout="${forecast.backend.responseTimeout}"` en el `http:request-config` ("Response Timeout" en ms; sin valor el conector usa `defaultResponseTimeout` = 10000 ms, https://docs.mulesoft.com/http-connector/latest/http-documentation) [diagnóstico §5, verificado en 1.10.4].
- Query params armados en una variable (`vars.forecastQueryParams` [nombre a confirmar]) con `src/main/resources/dwl/forecast-query-params.dwl` [nombre a confirmar] y usados en `http:query-params`, para poder verificarlos en MUnit (Q18, diagnóstico §9).
- `sendCorrelationId="NEVER"` hacia el tercero (Q17 [confirmar]).
- Sin `until-successful` ni reconexión (Q12). El conector reenvía GET ante "Remotely closed" en conexiones reutilizadas (diagnóstico §5); no es un reintento funcional.
- Sin `tls:context` propio: truststore por defecto de la JVM, **verificado** con JDK 17.0.11 contra `api.open-meteo.com` (Q15, diagnóstico §6); truststore/proxy del entorno de despliegue [confirmar] (Q21). Prohibido `insecure="true"` (`SEC-002`).
- Properties nuevas en `app-config.yaml` (Q9; nombres [confirmar]):
  ```yaml
  forecast:
    backend:
      protocol: "HTTPS"
      host: "api.open-meteo.com"
      port: "443"
      basePath: "/v1"
      responseTimeout: "5000"
  ```

### D5. Mapeo de respuesta (Q7, Q8, Q11)
- DataWeave `src/main/resources/dwl/get-weather-forecast-response.dwl` [nombre a confirmar]: recorre `payload.daily.time` por índice y arma `{ date: time[i], min: temperature_2m_min[i], max: temperature_2m_max[i], condition: <mapeo>(weather_code[i]) }`; agrega `city`, `region`, `country` del dataset, `temperatureUnit: "C"`, `source: "open-meteo"`. Devuelve los días que trae `daily.time` (Q11).
- Tabla `weather_code` → `condition` (Q8). Fuente: "WMO Weather interpretation codes (WW)" de https://open-meteo.com/en/docs; texto en inglés de la doc y traducción propuesta (a aprobar en el gate 3):

| Código | Doc (EN) | `condition` propuesta |
|---|---|---|
| 0 | Clear sky | Despejado |
| 1 | Mainly clear | Mayormente despejado |
| 2 | Partly cloudy | Parcialmente nublado |
| 3 | Overcast | Nublado |
| 45 | Fog | Niebla |
| 48 | Depositing rime fog | Niebla con escarcha |
| 51 | Light drizzle | Llovizna ligera |
| 53 | Moderate drizzle | Llovizna moderada |
| 55 | Dense drizzle | Llovizna intensa |
| 56 | Light freezing drizzle | Llovizna helada ligera |
| 57 | Dense freezing drizzle | Llovizna helada intensa |
| 61 | Slight rain | Lluvia ligera |
| 63 | Moderate rain | Lluvia moderada |
| 65 | Heavy rain | Lluvia intensa |
| 66 | Light freezing rain | Lluvia helada ligera |
| 67 | Heavy freezing rain | Lluvia helada intensa |
| 71 | Slight snowfall | Nevada ligera |
| 73 | Moderate snowfall | Nevada moderada |
| 75 | Heavy snowfall | Nevada intensa |
| 77 | Snow grains | Granos de nieve |
| 80 | Slight rain showers | Chubascos ligeros |
| 81 | Moderate rain showers | Chubascos moderados |
| 82 | Violent rain showers | Chubascos violentos |
| 85 | Slight snow showers | Chubascos de nieve ligeros |
| 86 | Heavy snow showers | Chubascos de nieve intensos |
| 95 | Thunderstorm | Tormenta |
| 96 | Thunderstorm with slight hail | Tormenta con granizo leve |
| 97 | Heavy thunderstorm | Tormenta fuerte |
| 99 | Thunderstorm with heavy hail | Tormenta con granizo fuerte |
| otro / ausente | — | Desconocido |

- La tabla vive en un módulo o variable DataWeave (`src/main/resources/dwl/wmo-condition.dwl` [nombre a confirmar]) para probarla aislada.

### D6. Errores (Q10)
| Origen | Tipo Mule | Status | `code` | Cuerpo |
|---|---|---|---|---|
| validación | `APP:CITY_REQUIRED` | 400 | `CITY_REQUIRED` | `dwl/error-response.dwl` (sin cambios) |
| validación | `APP:INVALID_DAYS` | 400 | `INVALID_DAYS` | `dwl/error-response.dwl` |
| dataset | `APP:CITY_NOT_FOUND` | 404 | `CITY_NOT_FOUND` | `dwl/error-response.dwl` |
| backend | `HTTP:TIMEOUT` | 504 | `BACKEND_TIMEOUT` | DW nuevo con `code`/`message` fijos |
| backend | `HTTP:CONNECTIVITY`, `HTTP:INTERNAL_SERVER_ERROR`, `HTTP:BAD_GATEWAY`, `HTTP:SERVICE_UNAVAILABLE`, `HTTP:GATEWAY_TIMEOUT` | 502 | `BACKEND_UNAVAILABLE` | DW nuevo con `code`/`message` fijos |
| cualquier otro (incl. 4xx del backend, `HTTP:TOO_MANY_REQUESTS` 429, 5xx sin tipo, `HTTP:PARSING`) | — | 500 | `INTERNAL_ERROR` | `dwl/internal-error-response.dwl` (sin cambios) |

- Tipos de error del `http:request` según https://docs.mulesoft.com/http-connector/latest/http-documentation (sección Request → Throws), verificados en el enum `HttpError` de 1.10.4. `HTTP:TIMEOUT` sólo para `TimeoutException`; toda otra falla de transporte, incluido TLS, es `HTTP:CONNECTIVITY` → 502 (diagnóstico §5). Los 5xx sin tipo (501, 505, …) no tienen `HTTP:*` y caen en el catch-all 500 [inferido] (Q19).
- **Decisión Q19 (gate 3, tomas, 2026-12-07)**: `HTTP:CONNECTIVITY` y 500/502/503/504 tipados → 502 `BACKEND_UNAVAILABLE`; 429 (`HTTP:TOO_MANY_REQUESTS`) y 5xx sin tipo → 500 `INTERNAL_ERROR` (catch-all). Implementado en `src/main/mule/forecast.xml:85` (502) y `:96` (catch-all); 429 cubierto por `get-weather-forecast-flow-backend-429-test` (`src/test/munit/forecast-test-suite.xml:1033`); 5xx sin tipo sin test (riesgo aceptado en el gate 8).
- Cuerpos 502/504: `src/main/resources/dwl/backend-error-response.dwl` [nombre a confirmar] con `code` y `message` fijos según el status (p. ej. `message` = "Weather provider timed out" / "Weather provider unavailable" [textos a confirmar]); nunca `error.description`.
- **Recomendado (diagnóstico §9, opción A; Q20)**: `on-error-propagate` por tipo `HTTP:*` en el handler del flujo, como el ejemplo oficial de https://docs.mulesoft.com/munit/latest/mock-event-processor (Mock Errors).
- Alternativa B: `error-mapping` en el `http:request` hacia `APP:BACKEND_TIMEOUT`/`APP:BACKEND_UNAVAILABLE`; no está verificado que un error de `mock-when` pase por el `error-mapping` [confirmar], por eso no se recomienda.
- Loggers de fin en cada `on-error-propagate` con `correlationId` y `category="${app.name}"`, sin payload (reglas `LOG-001`/`LOG-FIN-001` de WEATHER-1). Logger del error del backend en `WARN`/`ERROR` sin URL completa [confirmar].

### D7. Estrategia de test (MUnit)
- Suite nueva `src/test/munit/forecast-test-suite.xml` con el patrón de `src/test/munit/weather-test-suite.xml:16-18` (`http:request-config` de test a `localhost:${http.port}`, `munit:enable-flow-sources`, `http:request` con `target`/`targetValue="#[message]"`).
- El backend se mockea con `mock-when processor="http:request"` filtrando por `config-ref` del backend: respuesta 200 con payload de `src/test/resources/forecast/` (forma real verificada en `proposal.md`), o `munit-tools:then-return`/`error typeId` para `HTTP:TIMEOUT`, `HTTP:CONNECTIVITY`, `HTTP:INTERNAL_SERVER_ERROR`, `HTTP:SERVICE_UNAVAILABLE`, `HTTP:BAD_REQUEST`. Sintaxis desde la skill `munit-patterns` (plantillas verificadas), no de memoria.
- "Backend no invocado" → `verify-call` sobre `http:request` del backend con `times="0"` filtrando por `config-ref`; "parámetros enviados" → `verify-call times="1"` + aserción sobre `vars.forecastQueryParams` con `munit-tools:spy` antes de la llamada (`munit-patterns/references/official/spy-event-processor.adoc`), porque `with-attribute` compara atributos del procesador y no valores evaluados de `http:query-params` (diagnóstico §9, Q18).
- Error inesperado (500) → `mock-when` sobre el `flow-ref` a un sub-flow (como `weather-test-suite.xml:202-232`).
- Requisito "Configurar el backend por properties": escenario 1 por revisión estática (fase 5) y escenario 2 por prueba manual/UAT; no se cubre con MUnit.
- Regresión: `weather-test-suite.xml` y `health-test-suite.xml` sin cambios y en verde.

### D8. Documentación (Q13, Q16)
- `README.md`: sección del endpoint, tabla de errores 400/404/500/502/504, sistema externo en "Sistemas involucrados" (hoy dice "Servicios externos: Ninguno", `README.md` tabla "Sistemas involucrados"), properties del backend y atribución Open-Meteo (CC-BY 4.0).
- `postman/weather-api.postman_collection.json`: request `GET /api/weather/forecast`.

## Risks / Trade-offs

- [Free API sólo no comercial, sin SLA, 10.000 llamadas/día] → Q13 decide si es aceptable; 502/504 controlados; plan comercial fuera de alcance.
- [Cambios de forma de la respuesta de Open-Meteo] → la doc promete "no required parameters will be added"; el mapeo usa sólo `daily.*`; payload de ejemplo real en los tests.
- [Duplicación de validación de `city` con `/current`] → aceptada para no tocar `weather.xml`; refactor en ticket aparte.
- [Conectividad HTTPS saliente en los entornos] → [confirmar] con la persona antes del gate 9.
- [MUnit no debe salir a la red] → todo `http:request` del backend mockeado; el `http:request-config` HTTPS no abre conexión si no se ejecuta la operación [inferido].
- [`days` vacío como error y no como default] → podría sorprender a algún consumidor; Q2 lo hace explícito.

**Riesgos aceptados en el gate 8 (tomas, 2026-12-07):**
- [Test de error inesperado mockea el `flow-ref` interno] → `get-weather-forecast-flow-unexpected-error-test` (`src/test/munit/forecast-test-suite.xml:1074`) fuerza el error sobre el `flow-ref` a `call-forecast-backend-sub-flow` (D7); aceptado.
- [5xx sin tipo `HTTP:*` (501, 505, …) → 500 sin test] → cubierto sólo por revisión del catch-all (`src/main/mule/forecast.xml:96`); aceptado.
- [Override de properties del backend por entorno] → se verifica en UAT (gate 10), no con MUnit (D7).
- [`ERR-001` y `CFG-001` preexistentes] → a otro ticket.

## Migration Plan

Recurso nuevo, sin migración. Rollback: revertir el commit del change; `/current` y `/health` no dependen de los archivos nuevos. El único archivo compartido modificado es `global.xml` (agregado de una config) y `app-config.yaml` (agregado de claves).
