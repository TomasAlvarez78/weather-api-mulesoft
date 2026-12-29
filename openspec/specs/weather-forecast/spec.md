# weather-forecast Specification

## Purpose

Permite a los consumidores de la API consultar el pronóstico diario de una ciudad mediante `GET /api/weather/forecast?city=<ciudad>&days=<n>`, consultando el backend Open-Meteo Forecast API (https://open-meteo.com/en/docs) con la configuración del backend por properties, temperaturas en grados Celsius y manejo de errores de entrada y de backend.

> Creada al archivar el change `weather-2-add-weather-forecast-endpoint` (ticket WEATHER-2; `openspec/changes/archive/2026-12-07-weather-2-add-weather-forecast-endpoint/`). Las decisiones del contrato se aprobaron en el gate 3 (tomas, 2026-12-07; ver `proposal.md` → Decisiones del gate 3) y los riesgos aceptados en el gate 8 (ver `proposal.md` → Riesgos aceptados en el gate 8).

## Requirements

### Requirement: Consultar el pronóstico de una ciudad conocida
El sistema SHALL exponer `GET /api/weather/forecast?city=<ciudad>&days=<n>` y, para una ciudad conocida, consultar el backend de pronóstico (Open-Meteo Forecast API) y responder HTTP 200 JSON con `city`, `region`, `country`, `days` (lista de `{ date, min, max, condition }` en el orden del backend), `temperatureUnit` = `"C"` y `source` = `"open-meteo"`. `date` es la fecha local `yyyy-MM-dd`; `min`/`max` son las temperaturas diarias del backend.

#### Scenario: Pronóstico de 3 días de Almafuerte, Córdoba
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas en `daily.time` y sus valores de `temperature_2m_min`, `temperature_2m_max` y `weather_code`
- **THEN** el sistema responde HTTP 200 con `Content-Type: application/json`
- **AND** el cuerpo tiene `city` = `"Almafuerte"`, `region` = `"Córdoba"`, `country` = `"AR"`, `temperatureUnit` = `"C"` y `source` = `"open-meteo"`
- **AND** `days` tiene 3 elementos, en el orden de `daily.time`, cada uno con `date` igual a la fecha del backend, `min` y `max` iguales a los valores del backend para esa fecha y `condition` según el mapeo de condición

#### Scenario: Parámetros enviados al backend
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3`
- **THEN** el sistema invoca una sola vez `GET /v1/forecast` del backend con `latitude` = `-32.19227`, `longitude` = `-64.25569`, `daily` = `temperature_2m_max,temperature_2m_min,weather_code`, `forecast_days` = `3` y `timezone` = `America/Argentina/Cordoba`

### Requirement: Cantidad de días por defecto y límites
Cuando `days` no está presente, el sistema SHALL pedir 3 días al backend. Cuando `days` está presente y es válido (sólo dígitos decimales tras quitar espacios externos, valor entre 1 y 7 incluidos), el sistema SHALL pedir esa cantidad de días al backend. Si el backend informa al menos una fecha con alguna temperatura, el sistema SHALL devolver los días informados sin error, aunque sean menos que los pedidos (Q11 de WEATHER-2).

#### Scenario: Sin parámetro days
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el backend responde 200 con 3 fechas
- **THEN** el sistema invoca al backend con `forecast_days` = `3`
- **AND** responde HTTP 200 con 3 elementos en `days`

#### Scenario: Límite inferior days=1
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=1` y el backend responde 200 con 1 fecha
- **THEN** el sistema invoca al backend con `forecast_days` = `1`
- **AND** responde HTTP 200 con 1 elemento en `days`

#### Scenario: Límite superior days=7
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=7` y el backend responde 200 con 7 fechas
- **THEN** el sistema invoca al backend con `forecast_days` = `7`
- **AND** responde HTTP 200 con 7 elementos en `days`

#### Scenario: El backend informa menos días que los pedidos
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=7` y el backend responde 200 con 3 fechas en `daily.time` y sus temperaturas
- **THEN** el sistema invoca al backend con `forecast_days` = `7`
- **AND** responde HTTP 200 con 3 elementos en `days`, en el orden de `daily.time`

### Requirement: Rechazar una cantidad de días inválida
Cuando `days` está presente y no es válido (vacío, sólo espacios, no numérico, decimal, negativo, menor que 1 o mayor que 7), el sistema MUST responder HTTP 400 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"INVALID_DAYS"` y `timestamp` en ISO-8601 UTC con precisión de segundos, sin fracciones y con sufijo `Z` (`yyyy-MM-dd'T'HH:mm:ss'Z'`), sin invocar al backend.

#### Scenario: days fuera de rango por debajo
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=0`
- **THEN** el sistema responde HTTP 400 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"INVALID_DAYS"` y los campos `message`, `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)
- **AND** el backend no es invocado

#### Scenario: days fuera de rango por encima
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=8`
- **THEN** el sistema responde HTTP 400 con `code` = `"INVALID_DAYS"` y el backend no es invocado

#### Scenario: days no numérico
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=abc`
- **THEN** el sistema responde HTTP 400 con `code` = `"INVALID_DAYS"` y el backend no es invocado

#### Scenario: days decimal
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=2.5`
- **THEN** el sistema responde HTTP 400 con `code` = `"INVALID_DAYS"` y el backend no es invocado

#### Scenario: days vacío
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=`
- **THEN** el sistema responde HTTP 400 con `code` = `"INVALID_DAYS"` y el backend no es invocado

### Requirement: Identificar la ciudad del pronóstico sin distinguir mayúsculas ni espacios externos
El sistema SHALL reconocer el valor de `city` sin distinguir mayúsculas de minúsculas e ignorando espacios al inicio y al final, con las mismas reglas que `GET /api/weather/current`. La forma compuesta `<ciudad>, <provincia>` no se reconoce.

#### Scenario: Ciudad en minúsculas y con espacios
- **WHEN** un cliente envía `GET /api/weather/forecast?city=%20almafuerte%20` y el backend responde 200
- **THEN** el sistema responde HTTP 200 con el pronóstico de Almafuerte, Córdoba

#### Scenario: Forma compuesta de ciudad no reconocida
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte,%20C%C3%B3rdoba`
- **THEN** el sistema responde HTTP 404 con `code` = `"CITY_NOT_FOUND"` y el backend no es invocado

### Requirement: Rechazar la consulta de pronóstico sin ciudad
Cuando `city` no está presente, está vacío o sólo contiene espacios, el sistema MUST responder HTTP 400 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"CITY_REQUIRED"` y `timestamp` en formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, sin invocar al backend. Esta validación SHALL tener prioridad sobre la de `days` (Q3).

#### Scenario: Parámetro city ausente
- **WHEN** un cliente envía `GET /api/weather/forecast` sin query params
- **THEN** el sistema responde HTTP 400 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"CITY_REQUIRED"` y los campos `message`, `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)
- **AND** el backend no es invocado

#### Scenario: Parámetro city vacío
- **WHEN** un cliente envía `GET /api/weather/forecast?city=`
- **THEN** el sistema responde HTTP 400 con `code` = `"CITY_REQUIRED"` y el backend no es invocado

#### Scenario: Parámetro city con sólo espacios
- **WHEN** un cliente envía `GET /api/weather/forecast?city=%20%20`
- **THEN** el sistema responde HTTP 400 con `code` = `"CITY_REQUIRED"` y el backend no es invocado

#### Scenario: city ausente y days inválido
- **WHEN** un cliente envía `GET /api/weather/forecast?days=99`
- **THEN** el sistema responde HTTP 400 con `code` = `"CITY_REQUIRED"`

### Requirement: Informar ciudad desconocida en el pronóstico
Cuando `city` no corresponde a ninguna ciudad del dataset de ciudades y `days` es válido o está ausente, el sistema MUST responder HTTP 404 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"CITY_NOT_FOUND"` y `timestamp` en formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, sin invocar al backend. La validación de `days` SHALL tener prioridad sobre la de ciudad desconocida (Q3).

#### Scenario: Ciudad que no está en el dataset
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Atlantis`
- **THEN** el sistema responde HTTP 404 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"CITY_NOT_FOUND"` y los campos `message`, `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)
- **AND** el backend no es invocado

#### Scenario: Ciudad desconocida y days inválido
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Atlantis&days=0`
- **THEN** el sistema responde HTTP 400 con `code` = `"INVALID_DAYS"`

### Requirement: Describir la condición del día a partir del código WMO
El sistema SHALL convertir el `weather_code` diario del backend (código WMO, tabla "WMO Weather interpretation codes" de https://open-meteo.com/en/docs) en el texto `condition` según la tabla aprobada en el gate 3 (`design.md` D5, Q8). Un código ausente o no incluido en la tabla SHALL producir `condition` = `"Desconocido"` sin error.

#### Scenario: Código de cielo despejado
- **WHEN** un cliente consulta el pronóstico de Almafuerte y el backend devuelve `weather_code` = `0` para un día
- **THEN** ese día tiene `condition` = `"Despejado"`

#### Scenario: Código de tormenta
- **WHEN** un cliente consulta el pronóstico de Almafuerte y el backend devuelve `weather_code` = `95` para un día
- **THEN** ese día tiene `condition` = `"Tormenta"`

#### Scenario: Código no incluido en la tabla
- **WHEN** un cliente consulta el pronóstico de Almafuerte y el backend devuelve `weather_code` = `4` para un día
- **THEN** el sistema responde HTTP 200 y ese día tiene `condition` = `"Desconocido"`

### Requirement: Informar timeout del backend
Cuando el backend no responde dentro del timeout configurado, el sistema MUST responder HTTP 504 con `Content-Type: application/json` y el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"BACKEND_TIMEOUT"`, `message` es un texto fijo sin datos del backend (host, URL, detalle del error) y `timestamp` en formato `yyyy-MM-dd'T'HH:mm:ss'Z'`.

#### Scenario: El backend excede el timeout
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y la llamada al backend falla por timeout
- **THEN** el sistema responde HTTP 504 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"BACKEND_TIMEOUT"`, un `message` fijo sin datos del backend y los campos `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)

### Requirement: Informar backend no disponible
Cuando no se puede conectar con el backend (`HTTP:CONNECTIVITY`) o el backend responde 500, 502, 503 o 504 (`HTTP:INTERNAL_SERVER_ERROR`, `HTTP:BAD_GATEWAY`, `HTTP:SERVICE_UNAVAILABLE`, `HTTP:GATEWAY_TIMEOUT`), el sistema MUST responder HTTP 502 con `Content-Type: application/json` y el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"BACKEND_UNAVAILABLE"`, `message` es un texto fijo sin datos del backend y `timestamp` en formato `yyyy-MM-dd'T'HH:mm:ss'Z'`.

#### Scenario: Error de conectividad con el backend
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y la llamada al backend falla por conectividad
- **THEN** el sistema responde HTTP 502 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"BACKEND_UNAVAILABLE"`, un `message` fijo sin datos del backend y los campos `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)

#### Scenario: El backend responde 500
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el backend responde HTTP 500
- **THEN** el sistema responde HTTP 502 con `code` = `"BACKEND_UNAVAILABLE"`

#### Scenario: El backend responde 503
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el backend responde HTTP 503
- **THEN** el sistema responde HTTP 502 con `code` = `"BACKEND_UNAVAILABLE"`

### Requirement: Responder un error genérico ante un error inesperado en el pronóstico
Ante cualquier otro error durante el procesamiento (incluidas respuestas 4xx del backend, 429 `HTTP:TOO_MANY_REQUESTS` y 5xx sin tipo `HTTP:*`), el sistema MUST responder HTTP 500 con `Content-Type: application/json` y el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"INTERNAL_ERROR"`, `message` es un texto fijo sin detalle interno ni del backend y `timestamp` en formato `yyyy-MM-dd'T'HH:mm:ss'Z'` (Q10).

#### Scenario: El backend rechaza la consulta con 400
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el backend responde HTTP 400 con `{ "error": true, "reason": "..." }`
- **THEN** el sistema responde HTTP 500 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"INTERNAL_ERROR"`, un `message` fijo que no incluye el `reason` del backend y los campos `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)

#### Scenario: El backend responde 429
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el backend responde HTTP 429 (límite de la free API)
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend

#### Scenario: Error inesperado al procesar el pronóstico
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte` y el procesamiento falla con un error no previsto
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin detalle interno

### Requirement: Configurar el backend por properties
El sistema SHALL tomar host, puerto, protocolo, ruta base y timeout de respuesta del backend de properties de configuración (nombres según Q9), con valores por defecto en `src/main/resources/properties/app-config.yaml` que apuntan a `https://api.open-meteo.com:443/v1`, sin valores literales de host ni puerto en la configuración Mule y sin credenciales.

#### Scenario: Valores por defecto
- **WHEN** se revisa la configuración de la aplicación sin overrides de entorno
- **THEN** las properties del backend existen en `app-config.yaml` con protocolo `HTTPS`, host `api.open-meteo.com`, puerto `443`, ruta base `/v1` y un timeout de respuesta en milisegundos
- **AND** la configuración del `http:request` del backend referencia esas properties y no contiene host ni puerto literales

#### Scenario: Override por entorno
- **WHEN** la aplicación arranca con la property de host del backend sobrescrita (p. ej. `-D<property-host>=localhost`)
- **THEN** las llamadas al backend se dirigen al host sobrescrito

### Requirement: Informar error cuando el backend responde sin datos de pronóstico
Cuando el backend responde 200 sin `daily` o con `daily` null, el sistema MUST responder HTTP 500 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"INTERNAL_ERROR"` y `message` es un texto fijo sin datos del backend, y no una lista de días vacía (Q10 de WEATHER-2).

#### Scenario: Respuesta del backend sin daily
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con un JSON que no contiene `daily`
- **THEN** el sistema responde HTTP 500 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"INTERNAL_ERROR"`, un `message` fijo sin datos del backend y los campos `correlationId` y `timestamp` (formato `yyyy-MM-dd'T'HH:mm:ss'Z'`)
- **AND** el cuerpo no contiene `days`

#### Scenario: Respuesta del backend con daily null
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con `daily` = `null`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

### Requirement: Informar error cuando el pronóstico del backend no trae fechas
Cuando el backend responde 200 con `daily` pero `daily.time` está ausente, es null o está vacío, el sistema MUST responder HTTP 500 con `code` = `"INTERNAL_ERROR"` y el mismo formato de error.

#### Scenario: daily.time ausente
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con `daily` sin el campo `time`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

#### Scenario: daily.time null
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con `daily.time` = `null`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

#### Scenario: daily.time vacío
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con `daily.time` = `[]`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

### Requirement: Informar error cuando ningún día trae temperaturas
Cuando el backend responde 200 con fechas pero sin mínima ni máxima para ninguna de ellas, el sistema MUST responder HTTP 500 con `code` = `"INTERNAL_ERROR"` y el mismo formato de error.

#### Scenario: Fechas sin campos de temperatura
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas en `daily.time` y sin `temperature_2m_min` ni `temperature_2m_max`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

#### Scenario: Fechas con todas las temperaturas null
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas en `daily.time` y todos los valores de `temperature_2m_min` y `temperature_2m_max` en `null`
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`

### Requirement: Devolver el pronóstico cuando faltan algunas temperaturas
Cuando el backend responde 200 con fechas y al menos una temperatura, pero faltan otras, el sistema SHALL responder HTTP 200 con todos los días de `daily.time` y `null` en cada `min` o `max` faltante.

#### Scenario: Una temperatura null
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas, `temperature_2m_min` = `[17.2, null, 19.8]` y `temperature_2m_max` completo
- **THEN** el sistema responde HTTP 200 con 3 elementos en `days`
- **AND** el segundo día tiene `min` = `null` y `max` igual al valor del backend, y los demás días tienen `min` y `max` iguales a los del backend

#### Scenario: Array de temperaturas más corto que las fechas
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas, 2 valores en `temperature_2m_max` y `temperature_2m_min` completo
- **THEN** el sistema responde HTTP 200 con 3 elementos en `days`
- **AND** el tercer día tiene `max` = `null` y `min` igual al valor del backend

#### Scenario: Pronóstico con sólo temperaturas máximas
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con 3 fechas, `temperature_2m_max` completo y sin `temperature_2m_min`
- **THEN** el sistema responde HTTP 200 con 3 elementos en `days`
- **AND** todos los días tienen `min` = `null` y `max` igual al valor del backend para esa fecha

### Requirement: Informar error cuando la respuesta del backend no se puede interpretar
Cuando el backend responde 200 con un cuerpo que no se puede interpretar como JSON, el sistema MUST responder HTTP 500 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"INTERNAL_ERROR"` y `message` es un texto fijo sin datos del backend (Q10 de WEATHER-2).

#### Scenario: Respuesta 200 del backend que no es JSON
- **WHEN** un cliente envía `GET /api/weather/forecast?city=Almafuerte&days=3` y el backend responde 200 con un cuerpo que no es JSON válido
- **THEN** el sistema responde HTTP 500 con `code` = `"INTERNAL_ERROR"` y un `message` fijo sin datos del backend
- **AND** el cuerpo no contiene `days`
