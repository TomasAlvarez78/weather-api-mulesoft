# Tasks — WEATHER-3

> Plan según las decisiones P1–P7 de `proposal.md`, `diagnosis.md` y `design.md`. Aprobado en el gate 3 (tomas, 2026-12-29).
> Orden de la fase 4, aprobado en el gate 3: primero 2.1 (mulesoft-developer-expert) y después 3.1 a 3.5 (mulesoft-munit-creator). Al volver de la fase 5: 2.2 y después 3.6. Al volver del gate 8: sólo 3.7, sin cambios en el código de producción.
> Reproducción del defecto (3.2 y 3.3): correr esos tests en una copia temporal del repositorio, fuera del árbol de trabajo, con el `src/main/mule/forecast.xml` de `develop`. Nunca revertir el código en el árbol de trabajo.

## 1. Ajuste del plan según el gate 3 (mulesoft-spec-author)

- [x] 1.1 Registrar las decisiones P1–P7 en `openspec/changes/weather-3-fix-forecast-missing-daily/proposal.md` y aplicarlas a `specs/weather-forecast/spec.md`, `design.md` y este archivo, dentro del mismo change. Verificar que la spec no tiene marcas pendientes y que `openspec validate weather-3-fix-forecast-missing-daily --strict` no informa errores.

## 2. Corrección (mulesoft-developer-expert, fase 4)

- [x] 2.1 En `src/main/mule/forecast.xml`, dentro de `call-forecast-backend-sub-flow` y entre la llamada al backend y el mapeo, validar la respuesta con la condición de `design.md` D2 y lanzar el error interno de P4 (`APP:INVALID_BACKEND_RESPONSE`). Debe responder el catch-all existente, sin handler nuevo ni cambios en los mapeos 400/404/502/504. `src/main/resources/dwl/get-weather-forecast-response.dwl` no se modifica (D3). Verificar con los tests 3.2 a 3.4.

- [x] 2.2 Crear `src/main/resources/dwl/has-forecast-data.dwl` con la condición de `design.md` D2 y usarlo en `src/main/mule/forecast.xml`: asignar el resultado a `vars.hasForecastData` después de la llamada al backend y reemplazar la expresión inline del `choice`, que lanza `APP:INVALID_BACKEND_RESPONSE` cuando es `false`. Sin cambios de comportamiento ni del payload que recibe el mapeo (DW-001; decisión de tomas, 2026-12-29). Verificar que la revisión estática ya no informa DW-001 en `forecast.xml` y con 3.6.

## 3. MUnit (mulesoft-munit-creator, obligatorio, fase 4)

> Un test por escenario nuevo del delta, con el backend mockeado y sin salir a la red.

- [x] 3.1 Crear en `src/test/resources/forecast/` las respuestas del backend de cada escenario nuevo: sin `daily`; `daily` null; `daily.time` ausente, null y vacío (P1); sin campos de temperatura y con todas null (P2); una temperatura null y array más corto (P3); y un cuerpo que no es JSON (P6). Para "menos días que los pedidos" reutilizar `src/test/resources/forecast/open-meteo-3-days.json`. Verificar que cada archivo, salvo el de P6, es JSON válido y mantiene la forma de los existentes salvo el dato faltante.
- [x] 3.2 En `src/test/munit/forecast-test-suite.xml`, agregar los tests "Respuesta del backend sin daily" y "Respuesta del backend con daily null": 500 `INTERNAL_ERROR`, sin `days`. Verificar que en la copia temporal, con el `forecast.xml` de `develop`, fallan porque responde 200 (reproducen el defecto), y que pasan en el árbol de trabajo con 2.1.
- [x] 3.3 En `src/test/munit/forecast-test-suite.xml`, agregar los tests de P1 (3 escenarios) y P2 (2 escenarios): verificar que fallan en la copia temporal y pasan con 2.1. Agregar también el test "Respuesta 200 del backend que no es JSON" (P6): 500 `INTERNAL_ERROR`, `message` fijo, sin `days`. Este último es de regresión: ya pasa sin la corrección y no tiene que fallar en la copia temporal.
- [x] 3.4 En `src/test/munit/forecast-test-suite.xml`, agregar los tests "El backend informa menos días que los pedidos" (`days=7`, 3 fechas, 200 con 3 días) y los 2 escenarios de P3. Son de regresión: verificar que pasan; no tienen que fallar en la copia temporal.
- [x] 3.5 Ejecutar `forecast-test-suite.xml` y luego la suite completa una vez, con `run-budgeted.mjs`. Verificar que todo está en verde, incluidos los tests existentes, con cobertura de aplicación ≥ 80 % y de `get-weather-forecast-flow` ≥ 90 % (`.mule-agents/project-profile.json`).

- [x] 3.6 Después de 2.2, volver a ejecutar `src/test/munit/forecast-test-suite.xml` y luego la suite completa una vez, con `run-budgeted.mjs`. Los 11 tests nuevos cubren `src/main/resources/dwl/has-forecast-data.dwl`, así que no se agregan ni modifican tests. La reproducción en la copia temporal no se repite: no cambian los tests ni el código de `develop`. Verificar que todo está en verde y que se mantienen los umbrales de cobertura de 3.5.

- [x] 3.7 Crear `src/test/resources/forecast/open-meteo-only-max.json` (3 fechas, `temperature_2m_max` completo y sin `temperature_2m_min`) y agregar en `src/test/munit/forecast-test-suite.xml` el test "Pronóstico con sólo temperaturas máximas": 200 con 3 días, `min` null y `max` igual al backend (EVR-W3-01; gate 8, tomas, 2026-12-29). Es de regresión: pasa con y sin la corrección. Verificar que detecta el caso: en una copia temporal del repositorio, fuera del árbol de trabajo, debe fallar al quitar `default daily.temperature_2m_max[i]` de `src/main/resources/dwl/has-forecast-data.dwl`. Después ejecutar la suite completa una vez, con `run-budgeted.mjs`: 50 tests en verde (40 forecast, 9 weather, 1 health), con los umbrales de cobertura de 3.5.

## 4. Documentación y versión (fase 9, después del gate 8)

- [x] 4.1 En `README.md` (mulesoft-functional-doc), documentar el 500 ante una respuesta del backend sin datos de pronóstico, el tratamiento de datos incompletos, que `min` y `max` pueden ser null, la cantidad de tests y la entrada 1.1.1 del historial. Corregir también las líneas citadas de `call-forecast-backend-sub-flow` (`README.md:120`) y las menciones desactualizadas de que falta el tag `v1.1.0` (`README.md:274`, y también `:3` y `:5`). Verificar que coincide con la spec aprobada, con `src/main/mule/forecast.xml` y con `git tag -l`.
- [ ] 4.2 Versión 1.1.0 → 1.1.1 en `pom.xml` y `src/main/resources/properties/app-config.yaml` (mulesoft-release-manager, con confirmación de la persona). Verificar que ambos archivos quedan en sincronía y que sólo cambia la versión.

## Workflow follow-up

- Archivar el change sólo después del gate 10 y validar con `openspec validate --specs --strict`.
