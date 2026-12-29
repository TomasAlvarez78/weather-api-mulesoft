# Diagnóstico — WEATHER-3 (corto)

> Rama base: `develop` (172520e); `src/` y `pom.xml` sin diferencias con la rama de trabajo. Este documento es previo al gate 3. P1–P7, la opción A y el carril `fix` se aprobaron después (tomas, 2026-12-29): ver `proposal.md`.

## 1. Causa raíz

**Confirmada.** `(daily.time default [])` (`src/main/resources/dwl/get-weather-forecast-response.dwl:12`) reemplaza por una lista vacía la falta de `daily` o de `daily.time`. El mapeo termina bien, el flujo no lanza ningún error y el listener responde 200 (`src/main/mule/forecast.xml:119-134`).

- `[verificado]` en el mapeo: el `.dwl` del repositorio, ejecutado fuera del proyecto con el motor DataWeave 2.9.19 de `~/.m2`, devuelve `days: []` sin `daily`, con `daily` null y con `daily.time` ausente, null o vacío.
- `[inferido]` el 200 HTTP de punta a punta: no hay test que lo reproduzca. Lo hace la tarea 3.2.

## 2. Llegada al catch-all

Un `APP:*` sin handler propio cae en el catch-all (`src/main/mule/forecast.xml:96`). Los handlers anteriores listan tipos explícitos (`:52`, `:63`, `:74`, `:85`) y ninguno incluye el nuevo. El error va al primer On-Error que coincide, y `ANY` es el default (https://docs.mulesoft.com/mule-runtime/latest/on-error-scope-concept). `[verificado en documentación]`; en ejecución lo confirma 3.2.

El catch-all responde un cuerpo fijo (`src/main/resources/dwl/internal-error-response.dwl:4-9`), sin la descripción del error. `logException` vale `true` por defecto (misma URL): el runtime registra el tipo de error antes del handler, por lo que P5 no requiere código.

## 3. Comportamiento por caso

"Hoy" y "Con la corrección" salen de ejecutar el mapeo y la condición de `design.md` D2; los status HTTP son `[inferido]`. Supone aprobados los defaults de P1 a P3.

| Respuesta 200 del backend | Hoy | Con la corrección |
|---|---|---|
| Sin `daily`, `daily` null o `{}` | 200, `days: []` | 500 |
| `daily.time` ausente, null o `[]` (P1) | 200, `days: []` | 500 |
| Fechas con temperaturas ausentes, arrays vacíos o todo null (P2) | 200, `min` y `max` null | 500 |
| Sólo mínimas o sólo máximas, un null, o array más corto (P3) | 200, null en lo que falta | 200, igual |
| Menos fechas que las pedidas (Q11) | 200 con esas fechas | 200, igual |
| Temperaturas en 0, o sin `weather_code` | 200 | 200, igual |
| Cuerpo JSON vacío, JSON inválido, texto o HTML; `daily` texto; `time` texto, número u objeto (P6) | error de DataWeave → 500 | 500, igual |
| `daily` número o `[]`; cuerpo `null`, `[]` o XML | 200, `days: []` | 500, con la misma condición |
| Temperaturas no numéricas (P7) | 200 con esos valores | 200, igual |

Con un cuerpo vacío, el payload exacto que entrega el conector HTTP queda `[confirmar]`.

## 4. Quitar `default []`

**No corrige el defecto y, con la validación, es redundante.** Sin el default, `map` sobre null devuelve null (https://docs.mulesoft.com/dataweave/latest/dw-core-functions-map): la respuesta sería 200 con `days: null` `[verificado]`. Con la validación, el mapeo nunca recibe `time` null. Si en el gate 3 se rechaza el default de P1, el `default []` **debe** quedar para `daily.time` ausente o null.

## 5. Opciones

| Opción | A favor | En contra |
|---|---|---|
| **A. Validar entre la llamada y el mapeo, con `raise-error`** (recomendada) | Tipo de error propio en el log; mismo patrón que las otras validaciones del flujo (`forecast.xml:23-33`, `:40-44`); no toca el mapeo | Un componente más |
| B. `fail()` en el mapeo | Un solo archivo | El error sería una falla de expresión genérica, indistinguible de un defecto del mapeo; mezcla validación y transformación |
| C. Validar después del mapeo, sobre `days` | Condición más simple | Valida nuestra salida y no la respuesta del backend; depende de cómo el mapeo represente la ausencia |

## 6. Impacto

- Código: sólo `src/main/mule/forecast.xml`. Sin cambios de dependencias ni properties.
- Tests existentes: sin cambios esperados `[inferido]`. Las respuestas simuladas de pronóstico traen fechas y temperaturas (`src/test/resources/forecast/`), y los tests de error del backend fallan en la llamada, antes de la validación.
- `get-weather-forecast-flow-unexpected-error-test` (`src/test/munit/forecast-test-suite.xml:1074`) simula el `flow-ref` completo al sub-flow (`:1088`), así que no pasa por la validación ni la prueba. Los tests nuevos sí llegan al catch-all por un error real, lo que reduce el riesgo 1 aceptado en el gate 8 de WEATHER-2.
- Smoke de toolchain: en verde. `health-test-suite.xml`: 1 test, 0 errores, 0 fallas, con Mule EE 4.9.24 y Java 17. El build de Maven terminó en error sólo por la cobertura global (2,86 %), esperable al correr una suite.

## 7. Riesgo y carril

**Recomendación: mantener `fix`.** El 500 `INTERNAL_ERROR` ya es parte del contrato de `/forecast` (`openspec/specs/weather-forecast/spec.md:152`), Q10 ya estaba aprobada y `days: []` no figura en ninguna spec. No cambian recursos, parámetros ni campos.

Riesgo: los consumidores no están identificados (`README.md:262`) y alguno podría tratar `days: []` como "sin datos". Ante un 500 también podría reintentar y consumir cuota de Open-Meteo. En el gate 3 la persona debería confirmar que no conoce un consumidor que dependa de la lista vacía. Si existe, corresponde `breaking`, con aviso a consumidores.
