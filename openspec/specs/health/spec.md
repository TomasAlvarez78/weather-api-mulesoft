# health Specification

## Purpose

Define cómo responde `GET /api/health`, la señal de vida de la aplicación, ante un error no previsto. La respuesta exitosa del endpoint todavía no está especificada.

## Requirements

### Requirement: Responder un error genérico ante un error inesperado
Ante un error no previsto al procesar `GET /api/health`, el sistema MUST responder HTTP 500 con `Content-Type: application/json` y un cuerpo JSON con exactamente los campos `code`, `message`, `correlationId` y `timestamp`, sin detalles internos del error. `code` MUST ser `"INTERNAL_ERROR"`, `message` MUST ser el texto fijo `"Unexpected error processing the request"` y `timestamp` MUST estar en ISO-8601 UTC, con precisión de segundos y formato `yyyy-MM-dd'T'HH:mm:ss'Z'`.

#### Scenario: Error inesperado al procesar la consulta
- **WHEN** un cliente envía `GET /api/health` y el procesamiento falla con un error no previsto
- **THEN** el sistema responde HTTP 500 con `Content-Type: application/json`
- **AND** `code` es `"INTERNAL_ERROR"` y `message` es `"Unexpected error processing the request"`
- **AND** `correlationId` no está vacío
- **AND** `timestamp` cumple el formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, por ejemplo `2026-12-30T18:04:05Z`
- **AND** el cuerpo no tiene otros campos
