# Proposal — WEATHER-2: endpoint de pronóstico del clima

> Ticket: **WEATHER-2** · Change: `weather-2-add-weather-forecast-endpoint` · Carril: **feature** · Rama base: `develop` · Rama de trabajo: `WEATHER-2/add-weather-forecast-endpoint`
> Solicitado por: tomas · Fase 1 (proposal). Las preguntas Q1–Q16 (y Q17–Q21 de `diagnosis.md` §10) se resolvieron en el **gate 3** (tomas, 2026-12-07): ver "Decisiones del gate 3". Riesgos aceptados en el **gate 8** (tomas, 2026-12-07): ver "Riesgos aceptados en el gate 8".

## Why

Necesidad, en palabras del pedido: *"nuevo endpoint `GET /api/weather/forecast?city=&days=` que devuelve el pronóstico de una ciudad consultando el backend real Open-Meteo (`api.open-meteo.com/v1/forecast`, sin API key), con host/port por properties con valor por defecto en `app-config.yaml` y manejo de errores del backend (502/504). El endpoint actual `/api/weather/current` no cambia."*

Hoy la API sólo expone `GET /api/health` (`src/main/mule/health.xml:9-12`) y `GET /api/weather/current` con datos mock (`src/main/mule/weather.xml:12-75`); no hay pronóstico ni ninguna llamada a sistemas externos (`src/main/mule/global.xml:9-13` sólo define el listener). El cambio agrega la primera integración saliente de la aplicación.

## What Changes

- Nuevo recurso HTTP `GET /api/weather/forecast` con query params `city` (obligatorio) y `days` (opcional), servido por el listener existente `httpListenerConfig` (`src/main/mule/global.xml:11-13`).
- La ciudad se resuelve a coordenadas (latitud/longitud y zona horaria) con un dataset de ciudades incluido en la aplicación; con esas coordenadas se consulta `GET https://api.open-meteo.com/v1/forecast` (Open-Meteo Forecast API, https://open-meteo.com/en/docs).
- Respuesta JSON con el pronóstico diario (fecha, mínima, máxima y condición) en °C, con `source` = `"open-meteo"`.
- Configuración del backend (host, puerto, protocolo, ruta base, timeout) por properties, con valores por defecto en `src/main/resources/properties/app-config.yaml`.
- Errores: validación de entrada (400/404, mismo formato que `/current`), backend con timeout (504), backend no disponible (502) y error inesperado (500), sin exponer detalles del backend.
- Tests MUnit con el backend mockeado y documentación funcional (README; colección Postman según Q16).

No hay cambios incompatibles: `GET /api/weather/current` y `GET /api/health` no cambian.

## Capabilities

### New Capabilities
- `weather-forecast`: consulta del pronóstico diario por ciudad (contrato del recurso `GET /api/weather/forecast`, parámetros `city`/`days`, formato de respuesta, mapeo de condición y errores de entrada y de backend).

### Modified Capabilities
- (ninguna) — `current-weather` (`openspec/specs/current-weather/spec.md`) no cambia. Su requisito "Sin dependencias de sistemas externos" se refiere a la consulta de `/current` y sigue vigente; el test `get-current-weather-flow-no-external-calls-test` (`src/test/munit/weather-test-suite.xml:179-200`) debe seguir pasando sin cambios (regresión, ver `tasks.md`).

## Alcance

- Recurso `GET /api/weather/forecast?city=<ciudad>&days=<n>`.
- Dataset de ciudades con coordenadas (sólo Almafuerte, Córdoba; Q4/Q5).
- Llamada HTTPS a Open-Meteo Forecast API con configuración por properties y timeout.
- Mapeo de la respuesta del backend al contrato propio y de `weather_code` (WMO) a texto de condición.
- Manejo de errores del recurso (400, 404, 502, 504, 500).
- MUnit con backend mockeado; documentación funcional.
- Declaración en `tasks.md` del archivo ya modificado `.claude/rules/munit.md` (actualización de reglas del equipo con `install.mjs`, decidida por la persona; no es código de la integración).

## Fuera de alcance

- Cambios a `GET /api/weather/current` (flujo, DataWeave, dataset `mock/current-weather.json`, respuesta) y a `GET /api/health`.
- Geocodificación en línea (Geocoding API de Open-Meteo u otra): las coordenadas se fijan en el dataset (Q4).
- Otras unidades (°F), datos horarios, clima actual real, históricos, más de 7 días, varias ciudades por request.
- Caché de respuestas, reintentos/`until-successful` (Q12), circuit breaker.
- Plan comercial de Open-Meteo (`customer-api.open-meteo.com` + `apikey`) y gestión de credenciales (Q13).
- `error-handler` global (`ERR-001`) y host literal `0.0.0.0` del listener (`CFG-001`, `src/main/mule/global.xml:12`): hallazgos preexistentes, ticket aparte (igual que en WEATHER-1).
- Alineación del baseline de dependencias del equipo (MUnit/mmp/runtime de tests): ticket aparte (heredado de WEATHER-1).
- Autenticación, rate limiting propio, políticas de API Manager, despliegue.
- Commits y tags: otras fases. El bump de versión 1.0.0 → 1.1.0 (`pom.xml`, `app-config.yaml` `app.version`) se aplicó antes de aprobar el gate 8 y queda declarado en `tasks.md` (tarea 7.1).

## Sistemas afectados

| Sistema | Rol | Protocolo | Notas |
|---|---|---|---|
| Cliente HTTP consumidor | Origen de la consulta | HTTP, listener `httpListenerConfig` (`src/main/mule/global.xml:11-13`) | Consumidor no identificado (igual que WEATHER-1). |
| `weather-api` | Aplicación | Mule 4.9 (`mule-artifact.json:2`), HTTP connector 1.10.4 (`pom.xml:16`) | El HTTP connector ya es dependencia: la operación `http:request` no agrega dependencias [inferido; lo confirma el diagnóstico]. |
| Open-Meteo Forecast API | Destino (backend externo) | HTTPS `GET /v1/forecast`, sin API key | Free API: **sólo uso no comercial**, límite 10.000 llamadas/día, 5.000/hora, 600/min, sin garantía de disponibilidad, licencia CC-BY 4.0 (https://open-meteo.com/en/pricing, https://open-meteo.com/en/terms). Ver Q13. |
| Dataset de ciudades | Origen de coordenadas | Classpath | Coordenadas de Almafuerte de la Geocoding API de Open-Meteo (Q5). |

## Verificación contra la documentación de Open-Meteo (2026-12-07)

Fuente: https://open-meteo.com/en/docs (sección "API Documentation", "JSON Return Object", "Errors", "WMO Weather interpretation codes"). Diferencias con los defaults del orquestador marcadas como **corrección**.

| Punto | Documentación | Impacto |
|---|---|---|
| `latitude`, `longitude` | Float, obligatorios, WGS84 | Coinciden con el default. |
| `daily` | Lista separada por comas; `temperature_2m_max`, `temperature_2m_min` (°C) y `weather_code` ("The most severe weather condition on a given day", código WMO) son variables diarias válidas | Coinciden. |
| `timezone` | **Obligatorio si se piden variables `daily`**; default `GMT`; acepta nombres de la base de zonas horarias o `auto`; define los límites del día | **Corrección/precisión**: no es opcional; se propone la zona de la ciudad (Q6). |
| `forecast_days` | Entero **0–16**, default **7** | El rango propio 1–7 queda dentro del permitido; `0` es válido para el backend pero lo rechazamos nosotros (Q2). |
| `temperature_unit` | Default `celsius` | No hace falta enviarlo [verificado en la doc]. |
| `apikey` | "Only required to commercial use" | Sin API key en la free API (Q13). |
| Respuesta OK | JSON con `latitude`, `longitude`, `utc_offset_seconds`, `timezone`, `daily_units`, `daily: { time[], <variable>[] }` (arrays paralelos, `time` en ISO-8601) | El mapeo es por índice sobre `daily.time` (ver `design.md`). |
| Respuesta de error | HTTP **400** con `{ "error": true, "reason": "..." }` | Un 400 del backend indica un request mal armado por nosotros → Q10. |
| Códigos WMO | Tabla 0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 97, 99; "The API only returns numeric weather codes … map the codes on the client" | **Corrección**: la doc vigente describe 95 "Thunderstorm", 96 "Thunderstorm with slight hail", 97 "Heavy thunderstorm", 99 "Thunderstorm with heavy hail" (96/99 sólo en modelos con granizo explícito). Ver Q8. |

Comprobación real (2026-12-07, una llamada manual con `curl`, fuera de la aplicación): `GET https://api.open-meteo.com/v1/forecast?latitude=-32.19227&longitude=-64.25569&daily=temperature_2m_max,temperature_2m_min,weather_code&forecast_days=3&timezone=America/Argentina/Cordoba` → HTTP 200 con `daily.time` = 3 fechas `yyyy-MM-dd`, `daily_units.weather_code` = `"wmo code"`; con `forecast_days=17` → HTTP 400 `{"error":true,"reason":"Forecast days is invalid. Allowed range 0 to 16. Given 17."}`. Coincide con la doc.

## Decisiones del gate 3 (tomas, 2026-12-07)

Fuente: `.mule-agents/governance/WEATHER-2.json`, gate de fase 3 (aprobado por tomas el 2026-12-07).

- **Q1–Q12, Q14–Q18 y Q20**: aprobados los defaults propuestos tal cual (tabla de abajo y `diagnosis.md` §10).
- **Q13**: uso de la free API de Open-Meteo **aceptado**, con atribución CC-BY 4.0 ("Weather data by Open-Meteo.com") en el README.
- **Q19** (cierra también lo pendiente de Q10 sobre 429): `HTTP:CONNECTIVITY` y 500/502/503/504 del backend (`HTTP:INTERNAL_SERVER_ERROR`, `HTTP:BAD_GATEWAY`, `HTTP:SERVICE_UNAVAILABLE`, `HTTP:GATEWAY_TIMEOUT`) → **502 `BACKEND_UNAVAILABLE`**; **429** (`HTTP:TOO_MANY_REQUESTS`) y **5xx sin tipo** (501, 505, …) → **500 `INTERNAL_ERROR`** (catch-all).
- **Q21** (salida HTTPS en los entornos): se confirma antes del gate 9.

## Riesgos aceptados en el gate 8 (tomas, 2026-12-07)

Fuente: `.mule-agents/governance/WEATHER-2.json`, gate de fase 8.

1. El test de error inesperado (500) mockea el `flow-ref` interno a `call-forecast-backend-sub-flow` (`src/test/munit/forecast-test-suite.xml:1074`), no un error real del procesamiento.
2. Los 5xx sin tipo `HTTP:*` (501, 505, …) → 500 no tienen test; el comportamiento se sostiene por revisión del catch-all (`src/main/mule/forecast.xml:96`) y el diagnóstico (`diagnosis.md` §5, `[inferido]`).
3. El escenario "Override por entorno" de las properties del backend se verifica en UAT, no con MUnit.
4. Los hallazgos preexistentes `ERR-001` (sin `error-handler` global) y `CFG-001` (host literal `0.0.0.0` del listener) quedan para otro ticket.

## Preguntas abiertas (defaults propuestos; resueltas en el gate 3, ver arriba)

| # | Pregunta | Default propuesto | Confianza |
|---|---|---|---|
| Q1 | Reglas de `city` | Iguales a `/current`: obligatorio; ausente, vacío o sólo espacios → **400 `CITY_REQUIRED`**; normalización trim + minúsculas; forma `Ciudad, Provincia` no reconocida; desconocida → **404 `CITY_NOT_FOUND`**; mismo JSON de error `{ code, message, correlationId, timestamp }` con `timestamp` `yyyy-MM-dd'T'HH:mm:ss'Z'` (`openspec/specs/current-weather/spec.md`). | default del orquestador |
| Q2 | Reglas de `days` | Opcional; ausente → **3**. Si está presente: se aplica trim, debe ser sólo dígitos decimales y valer entre **1 y 7** (incluidos). Vacío, sólo espacios, `0`, `8`, `-1`, `2.5`, `abc` → **400 `INVALID_DAYS`** (mismo formato de error). | default del orquestador; el tratamiento de `days=` vacío como error (y no como ausente) es propuesta del spec-author [confirmar] |
| Q3 | Orden de validación cuando hay varios errores | `CITY_REQUIRED` → `INVALID_DAYS` → `CITY_NOT_FOUND`. Ninguno de los tres invoca al backend. | propuesta [confirmar] |
| Q4 | Dónde viven las coordenadas | **Dataset nuevo** `src/main/resources/mock/cities.json` (clave = nombre normalizado; campos `city`, `region`, `country`, `latitude`, `longitude`, `timezone`). **No** se agregan al dataset de `/current`: `get-current-weather.dwl:6` devuelve la entrada completa (`dataset[cityKey]`), por lo que agregar `latitude`/`longitude` a `mock/current-weather.json` cambiaría la respuesta de `/current`. Nombre de archivo [confirmar]. | **corrección** del default del orquestador (que dejaba ambas opciones) |
| Q5 | Coordenadas y ciudades del dataset | Sólo Almafuerte, Córdoba: `latitude` = **-32.19227**, `longitude` = **-64.25569**, `timezone` = `America/Argentina/Cordoba`. Fuente: Geocoding API de Open-Meteo (https://open-meteo.com/en/docs/geocoding-api), `GET https://geocoding-api.open-meteo.com/v1/search?name=Almafuerte&count=10&language=es&format=json`, resultado `id` 3866237, `feature_code` `PPL`, `admin1` "Provincia de Córdoba", `admin2` "Departamento de Tercero Arriba" (consultado 2026-12-07). Se descartan los homónimos de Misiones y el aeródromo (`AIRF`, id 3866238). | [verificado] (fuente citable) |
| Q6 | Valor de `timezone` enviado al backend | La zona de la ciudad del dataset (`America/Argentina/Cordoba`), para que `date` sea la fecha local de la ciudad. Alternativa: `auto` (la doc lo permite; evita guardar la zona). | propuesta [confirmar] |
| Q7 | Forma de la respuesta 200 | `{ "city", "region", "country", "days": [ { "date": "yyyy-MM-dd", "min": <número>, "max": <número>, "condition": "<texto>" } ], "temperatureUnit": "C", "source": "open-meteo" }`; `days` ordenado por fecha y con tantos elementos como `days` pedido; `min`/`max` tal como los devuelve el backend (1 decimal, sin redondeo propio). | default del orquestador; detalle de redondeo [confirmar] |
| Q8 | Mapeo `weather_code` → `condition` | Texto **en español** (consistente con `/current`, que devuelve "Parcialmente nublado", `src/main/resources/mock/current-weather.json:8`), traducido de la tabla WMO de https://open-meteo.com/en/docs (tabla completa en `design.md` D5). Código no listado o ausente → `"Desconocido"`. Alternativa: textos en inglés tal cual la doc. | propuesta [confirmar] (traducciones a revisar) |
| Q9 | Nombres y valores de properties del backend | `forecast.backend.host` = `api.open-meteo.com`, `forecast.backend.port` = `443`, `forecast.backend.protocol` = `HTTPS`, `forecast.backend.basePath` = `/v1`, `forecast.backend.responseTimeout` = `5000` (ms), con default en `src/main/resources/properties/app-config.yaml`. Nombres y el valor del timeout [confirmar]. | default del orquestador; timeout = propuesta |
| Q10 | Mapeo de errores del backend | `HTTP:TIMEOUT` → **504 `BACKEND_TIMEOUT`**; `HTTP:CONNECTIVITY` y respuestas 5xx del backend (`HTTP:INTERNAL_SERVER_ERROR`, `HTTP:BAD_GATEWAY`, `HTTP:SERVICE_UNAVAILABLE`, `HTTP:GATEWAY_TIMEOUT`, tipos según https://docs.mulesoft.com/http-connector/latest/http-documentation) → **502 `BACKEND_UNAVAILABLE`**; cualquier otro error (incluye 4xx del backend como 400 o `HTTP:TOO_MANY_REQUESTS` 429, y respuesta del backend que no se puede mapear) → **500 `INTERNAL_ERROR`** con el cuerpo fijo actual. `message` fijo, sin datos del backend (ni host, ni URL, ni `reason`). | default del orquestador; **a decidir**: si 429 (límite de la free API) debería ser 502 en lugar de 500 [confirmar] |
| Q11 | Respuesta 200 del backend con datos incompletos (p. ej. menos fechas que las pedidas o arrays de distinto largo) | Se devuelven los días que trae `daily.time`, sin error. Alternativa: 502. | propuesta [confirmar] |
| Q12 | Reintentos ante fallas del backend | Sin reintentos (un solo intento; el timeout acota la espera). | propuesta [confirmar] |
| Q13 | Uso de la free API de Open-Meteo | Sólo es para uso **no comercial**, con límites de 10.000 llamadas/día y licencia CC-BY 4.0 que exige atribución (https://open-meteo.com/en/terms). Default: aceptable para este proyecto (sin API key, como pide la necesidad); atribución "Weather data by Open-Meteo.com" en el README. Si el uso es comercial, hace falta el plan de clientes (`customer-api.open-meteo.com` + `apikey`, fuera de alcance). | **[confirmar] — decisión de la persona** |
| Q14 | Ubicación de la implementación | Flujo nuevo en un archivo nuevo `src/main/mule/forecast.xml` (no se toca `weather.xml`); `http:request-config` del backend en `src/main/mule/global.xml` junto al listener. Se reutilizan sin cambios `dwl/error-response.dwl` (400/404) y `dwl/internal-error-response.dwl` (500). | propuesta [confirmar en gate 3; el diagnóstico la detalla] |
| Q15 | Validación TLS de HTTPS | Sin `tls:context` propio: truststore por defecto de la JVM. | [inferido] — el diagnóstico lo verifica en https://docs.mulesoft.com/http-connector/latest/ |
| Q16 | Documentación | Ampliar `README.md` (endpoint, errores, sistema externo, atribución) y agregar el request a `postman/weather-api.postman_collection.json`. | propuesta [confirmar] |

## Carril propuesto

**feature** (coincide con `.mule-agents/governance/WEATHER-2.json`). Motivo: agrega un recurso nuevo y una dependencia de sistema externo sin cambiar el contrato existente (`/current` y `/health` intactos); no es `breaking` porque ningún consumidor actual se ve afectado. Nota: es la primera llamada saliente de la aplicación (riesgos de disponibilidad, licencia y límites del backend, Q10–Q13); si en el gate 3 se decidiera modificar `/current` (p. ej. compartir dataset, Q4), el impacto sobre su contrato se revisa en ese momento.

## Impact

- Código nuevo: flujo del recurso, configuración de `http:request` hacia el backend, dataset de ciudades, DataWeave de request/respuesta/errores, suite MUnit (ver `tasks.md`).
- Código modificado: `src/main/mule/global.xml` (configuración del `http:request`, Q14), `src/main/resources/properties/app-config.yaml` (properties `forecast.backend.*`, Q9).
- Sin cambios: `src/main/mule/weather.xml`, `src/main/mule/health.xml`, `src/main/resources/mock/current-weather.json`, `src/main/resources/dwl/*.dwl` existentes.
- Dependencias: ninguna nueva prevista (HTTP connector 1.10.4 ya presente, `pom.xml:16,52-57`) [inferido; lo confirma el diagnóstico]. Si hiciera falta alguna, pasa por `mulesoft-dependency-auditor` y gate humano.
- Operación: dependencia de disponibilidad de un servicio externo sin SLA; salida HTTPS a `api.open-meteo.com:443` desde el entorno de ejecución [confirmar conectividad en los entornos de despliegue].
- Documentación: `README.md` y colección Postman (Q16).
- Archivo ajeno al código ya modificado en la rama: `.claude/rules/munit.md` (reglas del equipo actualizadas con `install.mjs`, decisión de la persona); declarado en `tasks.md` para que `govern.mjs scope` no lo marque.
