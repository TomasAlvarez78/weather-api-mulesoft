# health-time Specification

## Purpose

Permite comprobar que la aplicación está en funcionamiento y conocer la hora actual de su JVM, en la zona horaria de la JVM, mediante `GET /api/health/time`.

## Requirements

### Requirement: Informar la señal de vida con la hora de la JVM
El sistema SHALL responder a `GET /api/health/time` con HTTP 200 y un cuerpo JSON con `status` = `"UP"` y `time`, la hora de la JVM calculada en cada llamada.

#### Scenario: Consulta de la hora de la JVM
- **WHEN** un cliente envía `GET /api/health/time`
- **THEN** el sistema responde HTTP 200 con `Content-Type: application/json`
- **AND** `status` es `"UP"`
- **AND** `time` cumple el formato `yyyy-MM-ddTHH:mm:ss.SSS±HH:mm`
- **AND** `time` corresponde a la hora actual, entre el envío de la solicitud y la recepción de la respuesta, con una tolerancia de 1 segundo

### Requirement: Expresar la hora en la zona horaria de la JVM
El sistema SHALL escribir `time` en ISO-8601, en la zona horaria de la JVM, siempre con 3 decimales en los segundos y con el desfase numérico `±HH:mm`. Con desfase cero SHALL escribir `+00:00` y no `Z`.

#### Scenario: JVM en UTC
- **WHEN** la JVM está en UTC y un cliente envía `GET /api/health/time`
- **THEN** `time` termina en `+00:00`, por ejemplo `2026-12-30T18:04:05.123+00:00`

### Requirement: Responder un error genérico ante un error inesperado
Ante un error no previsto al procesar `GET /api/health/time`, el sistema MUST responder HTTP 500 con `Content-Type: application/json` y un cuerpo JSON con exactamente los campos `code`, `message`, `correlationId` y `timestamp`, sin detalles internos del error. `code` MUST ser `"INTERNAL_ERROR"`, `message` MUST ser el texto fijo `"Unexpected error processing the request"` y `timestamp` MUST estar en ISO-8601 UTC, con precisión de segundos y formato `yyyy-MM-dd'T'HH:mm:ss'Z'`.

#### Scenario: Error inesperado al procesar la consulta
- **WHEN** un cliente envía `GET /api/health/time` y el procesamiento falla con un error no previsto
- **THEN** el sistema responde HTTP 500 con `Content-Type: application/json`
- **AND** `code` es `"INTERNAL_ERROR"` y `message` es `"Unexpected error processing the request"`
- **AND** `correlationId` no está vacío
- **AND** `timestamp` cumple el formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, por ejemplo `2026-12-30T18:04:05Z`
- **AND** el cuerpo no tiene otros campos
