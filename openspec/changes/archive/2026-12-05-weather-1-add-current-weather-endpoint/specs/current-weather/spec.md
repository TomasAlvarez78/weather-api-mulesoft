# Spec Delta — current-weather

## Purpose

Permite a los consumidores de la API consultar el clima actual de una ciudad mediante `GET /api/weather/current?city=<ciudad>`, con datos mock incluidos en la aplicación y temperatura en grados Celsius.

> Los formatos de respuesta, la forma de identificar la ciudad, los códigos de error y el formato de `timestamp` fueron aprobados en el gate 3 (tomas, 2026-12-04; ver `proposal.md` → Decisiones). El requisito de error inesperado (HTTP 500 `INTERNAL_ERROR`) se incorporó por decisión de tomas tras la revisión estática (2026-12-04; ver `proposal.md` → Decisiones posteriores a la fase 5). La precisión de `timestamp` (segundos, sin fracciones) se aclaró por decisión P6-3 de tomas (2026-12-04; ver `proposal.md` → Decisiones durante la fase 6), consistente con el ejemplo aprobado en el gate 3; no es un requisito nuevo.

## ADDED Requirements

### Requirement: Consultar el clima actual de una ciudad conocida
El sistema SHALL exponer `GET /api/weather/current` con el query param `city`. Cuando `city` corresponde a una ciudad del dataset mock, el sistema SHALL responder HTTP 200 con `Content-Type: application/json` y un objeto con los campos `city`, `region`, `country`, `temperature` (número), `temperatureUnit` (`"C"`), `condition`, `humidity` (número) y `source` (`"mock"`).

#### Scenario: Clima actual de Almafuerte, Córdoba
- **WHEN** un cliente envía `GET /api/weather/current?city=Almafuerte`
- **THEN** el sistema responde HTTP 200 con `Content-Type: application/json`
- **AND** el cuerpo tiene `city` = `"Almafuerte"`, `region` = `"Córdoba"`, `country` = `"AR"`, `temperatureUnit` = `"C"` y `source` = `"mock"`
- **AND** `temperature` y `humidity` son numéricos

### Requirement: Identificar la ciudad sin distinguir mayúsculas ni espacios externos
El sistema SHALL reconocer el valor de `city` sin distinguir mayúsculas de minúsculas e ignorando espacios al inicio y al final. La forma compuesta `<ciudad>, <provincia>` no se reconoce.

#### Scenario: Ciudad en minúsculas y con espacios
- **WHEN** un cliente envía `GET /api/weather/current?city=%20almafuerte%20`
- **THEN** el sistema responde HTTP 200 con el clima de Almafuerte, Córdoba

#### Scenario: Forma compuesta de ciudad no reconocida
- **WHEN** un cliente envía `GET /api/weather/current?city=Almafuerte,%20C%C3%B3rdoba`
- **THEN** el sistema responde HTTP 404 con `code` = `"CITY_NOT_FOUND"`

### Requirement: Rechazar la consulta sin ciudad
Cuando `city` no está presente, está vacío o sólo contiene espacios, el sistema MUST responder HTTP 400 con un JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"CITY_REQUIRED"` y `timestamp` en ISO-8601 UTC con precisión de segundos y sin fracciones de segundo, formato `yyyy-MM-dd'T'HH:mm:ss'Z'` (p. ej. `2026-12-04T15:30:00Z`), sin exponer detalles internos.

#### Scenario: Parámetro city ausente
- **WHEN** un cliente envía `GET /api/weather/current` sin query params
- **THEN** el sistema responde HTTP 400 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"CITY_REQUIRED"` y los campos `message`, `correlationId` y `timestamp`
- **AND** `timestamp` está en formato ISO-8601 UTC con precisión de segundos, sin fracciones de segundo y con sufijo `Z` (`yyyy-MM-dd'T'HH:mm:ss'Z'`)

#### Scenario: Parámetro city vacío
- **WHEN** un cliente envía `GET /api/weather/current?city=`
- **THEN** el sistema responde HTTP 400 con `code` = `"CITY_REQUIRED"`

#### Scenario: Parámetro city con sólo espacios
- **WHEN** un cliente envía `GET /api/weather/current?city=%20%20`
- **THEN** el sistema responde HTTP 400 con `code` = `"CITY_REQUIRED"`

### Requirement: Informar ciudad desconocida
Cuando `city` no corresponde a ninguna ciudad del dataset mock, el sistema MUST responder HTTP 404 con el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"CITY_NOT_FOUND"` y `timestamp` en ISO-8601 UTC con precisión de segundos y sin fracciones de segundo, formato `yyyy-MM-dd'T'HH:mm:ss'Z'` (p. ej. `2026-12-04T15:30:00Z`), sin exponer detalles internos.

#### Scenario: Ciudad que no está en el mock
- **WHEN** un cliente envía `GET /api/weather/current?city=Atlantis`
- **THEN** el sistema responde HTTP 404 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"CITY_NOT_FOUND"` y los campos `message`, `correlationId` y `timestamp`
- **AND** `timestamp` está en formato ISO-8601 UTC con precisión de segundos, sin fracciones de segundo y con sufijo `Z` (`yyyy-MM-dd'T'HH:mm:ss'Z'`)

### Requirement: Responder un error genérico ante un error inesperado
Ante un error no previsto durante el procesamiento de la consulta, el sistema MUST responder HTTP 500 con `Content-Type: application/json` y el JSON de error `{ code, message, correlationId, timestamp }` donde `code` = `"INTERNAL_ERROR"`, `message` es un texto fijo sin detalle interno (no incluye `error.description` ni `error.detailedDescription`) y `timestamp` está en ISO-8601 UTC sin fracciones de segundo (p. ej. `2026-12-04T15:30:00Z`).

#### Scenario: Error inesperado al procesar la consulta
- **WHEN** un cliente envía `GET /api/weather/current?city=Almafuerte` y el procesamiento falla con un error no previsto
- **THEN** el sistema responde HTTP 500 con `Content-Type: application/json`
- **AND** el cuerpo tiene `code` = `"INTERNAL_ERROR"`, un `message` fijo sin detalle interno y los campos `correlationId` y `timestamp`
- **AND** `timestamp` está en formato ISO-8601 UTC con precisión de segundos, sin fracciones de segundo y con sufijo `Z` (`yyyy-MM-dd'T'HH:mm:ss'Z'`)

### Requirement: Sin dependencias de sistemas externos
El sistema SHALL resolver la consulta sólo con datos incluidos en la aplicación, sin invocar servicios externos.

#### Scenario: Respuesta sin llamadas a servicios externos
- **WHEN** un cliente consulta `GET /api/weather/current?city=Almafuerte`
- **THEN** el sistema responde HTTP 200 con el clima mock de Almafuerte, Córdoba
- **AND** el procesamiento de la consulta no realiza ninguna llamada saliente a servicios externos
