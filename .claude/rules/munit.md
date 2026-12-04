---
paths:
  - "src/test/munit/**"
  - "src/test/resources/**"
---
<!-- GENERADO por scripts/build-targets.mjs desde src/ — no editar a mano -->

# MUnit

- Una suite por archivo de flujos: `<archivo-flujos>-test-suite.xml`.
- Naming de tests: `<flujo>-<escenario>-test` (p. ej. `get-customer-flow-not-found-test`).
- Cada escenario de la spec (WHEN/THEN) tiene al menos un test; cada flujo modificado tiene tests de camino feliz y de error.
- Mockear **sistemas externos** (`mock-when`), nunca el flujo bajo prueba.
- Payloads y respuestas de ejemplo en `src/test/resources/` (no inline largos).
- Asserts sobre resultado observable (payload, status, variables relevantes), no sobre detalles internos.
- Ejecutar primero sólo la suite/test afectado; build completo al final.

<!-- MERGE-POINT: corporate -->
