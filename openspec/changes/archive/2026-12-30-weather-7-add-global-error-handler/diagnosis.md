# Diagnosis — WEATHER-7

> Fase 2, modo `diagnose` (short) · Base: `develop` (`c6c4cf4`) · Carril: fix
> Confianza: `[verificado]` visto en el código o ejecutado · `[inferido]` · `[confirmar]`
> Las pruebas se hicieron en una copia fuera del repositorio. No son la implementación.
> Actualizado después del gate 3 (2026-12-30) con las decisiones P1 a P4.

## Conclusión

El diseño funciona y el carril **fix** se confirma: nadie depende del 500 actual (P3). No hay bloqueantes ni contradicciones con `proposal.md`.

- **El handler global solo no alcanza**: el cliente sigue recibiendo la misma respuesta que hoy, aunque ERR-001 ya figure resuelto. Hacen falta las dos partes. `[verificado]`
- **Hoy el 500 expone detalle interno**: ante un error real de DataWeave, el cuerpo incluye el mensaje, el script y la traza. `[verificado]`
- **Los dos tests se pueden escribir sin tocar producción** (P1). `[verificado]`
- **Un ajuste al diseño**: `flow.name` no sirve en el logger global; se reemplazó en `design.md` D1.

## Causa

Los listeners de `src/main/mule/health.xml:11` y `:17` no tienen `http:error-response`, sus flujos no tienen handler, y `src/main/mule/global.xml` no define `defaultErrorHandler-ref`. El listener responde entonces 500 con la descripción del error como texto. `[verificado]`

## Pruebas

Java 17.0.11, Maven 3.9.15 offline, runtime de tests 4.9.24, con `run-budgeted.mjs`. Las etapas parciales usan `mvn -o test -Dmunit.test=health.*`. Logs en `.mule-agents/runs/weather-7-add-global-error-handler/aux/phase-2-probe/`.

| # | Etapa | Lo que recibe el cliente | Tests de error |
|---|---|---|---|
| 1 | Código actual | 500, `text/plain; charset=UTF-8`. Cuerpo vacío con el error simulado; con un error real, el detalle interno | Fallan los 2 |
| 3 | Sólo handler global | Igual que en 1, aunque el handler se ejecuta y registra el error | Fallan los 2 |
| – | Sólo `http:error-response` | 500, `application/json`, cuerpo vacío | Fallan los 2 |
| 4 | Diseño completo | 500, `application/json`, los cuatro campos, en los dos endpoints | Pasan los 2 |

**1. Detalle expuesto.** El error simulado no tiene descripción, por eso su cuerpo sale vacío. Para ver un error real se usó un flujo de prueba, también sin handler ni `http:error-response`, con `'abc' as Number`:

```
status=500 contentType=text/plain; charset=UTF-8
"Cannot coerce String (abc) to Number
1| output application/json --- { n: 'abc' as Number }
Trace:
  at anonymous::main (line: 1, column: 34)" evaluating expression: ...
```

Que health responda igual ante un error real es `[inferido]`: usa el mismo listener y tampoco tiene handler.

**2. Mock (P1).** `mock-when` sobre `mule:set-payload` con `MULE:EXPRESSION` funciona en `get-health-flow` y `get-health-time-flow`: el runtime registra `Error type: MULE:EXPRESSION`. La documentación sólo excluye Logger y Transform Message (`munit-patterns/references/official/mock-event-processor.adoc:55`) y admite errores de los módulos que usa el flujo (`:157`). La alternativa del sub-flow no se probó porque no hizo falta.

**4. Diseño completo.** Cuerpo recibido en `/api/health/time`:

```json
{
  "code": "INTERNAL_ERROR",
  "message": "Unexpected error processing the request",
  "correlationId": "fed95399-a1a2-4a82-b97d-5f9ee71e4dea",
  "timestamp": "2026-12-30T19:55:47Z"
}
```

- `mvn -o clean test`: BUILD SUCCESS, 53 de 53 (40 forecast, 9 weather, 4 health), cobertura 100 % (40 procesadores). `mvn -o package -DskipTests`: BUILD SUCCESS.
- `flow.name` en el handler global vale `global-error-handler`. Con `attributes.listenerPath` el log identifica el endpoint: `Error no previsto status=500 path=/api/health/time correlationId=b5c3df18-…`.
- El runtime registra además el error completo, con el flujo y el componente que fallaron. El detalle queda en el log y no en la respuesta.
- `check.mjs`: ERR-001 aparece con el código actual y desaparece ya con sólo el handler global. El chequeo no detecta la corrección a medias; los tests sí.

**5. `weather.xml` y `forecast.xml`.** Idénticos al repositorio (`cmp`). En la suite completa, sus errores los registran sus propios handlers y el global se ejecuta sólo en los dos tests nuevos. `[verificado]`

Una corrida previa de la suite completa falló por una suite de prueba ya borrada que seguía en `target/`; con `clean` pasó. No es un problema del diseño.

## Impacto

| Archivo | Cambio |
|---|---|
| `src/main/mule/global.xml:2-7` y antes de `:24` | Namespace `ee`, `<configuration>` y handler. Las configuraciones HTTP no cambian, pero bajan 2 líneas. |
| `src/main/mule/health.xml:11` y `:17` | `http:error-response` en cada listener. Los `set-payload` (`:12` y `:18`) no cambian. |
| `src/test/munit/health-test-suite.xml:56` | Dos tests antes del cierre. Los existentes no cambian. |
| `README.md` | Errores de health, 53 tests, ERR-001, citas a líneas e historial (tarea 3.1). |
| `pom.xml:6`, `src/main/resources/properties/app-config.yaml` | Sólo la versión. |

**Consumidores**: el status sigue siendo 500. Cambian el `Content-Type` (`text/plain` → `application/json`) y el cuerpo. Las respuestas exitosas no cambian.

## Riesgos

| Riesgo | Mitigación |
|---|---|
| Un listener futuro hereda el handler, pero no el `http:error-response`: expondría detalle interno con ERR-001 en verde | Documentarlo en el README (tarea 3.1) |
| Alguien lee el texto actual del 500 de health | Descartado por tomas en el gate 3 (P3) |
| Los tests usan el puerto 8081 fijo | No tener la aplicación levantada al correrlos |
| El 500 se probó en MUnit, no en la aplicación desplegada | Aceptado en el pedido: el UAT comprueba sólo las respuestas exitosas |

## Carril

**fix** confirmado: corrige la respuesta ante errores, sin cambiar el status, las respuestas exitosas ni los recursos. Nadie depende de la respuesta 500 actual (P3).

## Opciones

- **A (recomendada)**: handler global y `http:error-response` en los dos listeners, con el mock de `set-payload`. Probada completa.
- **B**: la opción A, extrayendo un sub-flow para mockear su `flow-ref`. Cumple la letra de `.claude/rules/munit.md:19`, pero cambia producción sólo para el test. Descartada en el gate 3 (P1).

## Preguntas del gate 3

Resueltas por tomas el 2026-12-30, con los defaults propuestos. No quedan preguntas abiertas.

| # | Pregunta | Decisión |
|---|---|---|
| P1 | ¿Se acepta mockear `set-payload`? Funciona, pero `.claude/rules/munit.md:19` pide mockear un `flow-ref` o un conector, y `:13` pide no mockear el flujo bajo prueba. Acá se simula sólo la falla de un componente. | Sí, como excepción para los dos tests de error, sin sub-flow en producción. |
| P2 | ¿Dónde se especifica el error? | Un requisito nuevo en `health-time` y una spec `health` sólo con el requisito de error. |
| P3 | ¿Alguien depende del `text/plain` actual del 500 de health? El repositorio no nombra ningún consumidor (`README.md:29`). | Nadie depende de él; se mantiene `fix`. |
| P4 | ¿Qué identifica el origen en el log del handler global, dado que `flow.name` no sirve? | `attributes.listenerPath`, con `n/a` si el flujo no es HTTP. |
