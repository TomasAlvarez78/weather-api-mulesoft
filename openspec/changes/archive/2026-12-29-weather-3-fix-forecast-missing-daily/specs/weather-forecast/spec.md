# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
