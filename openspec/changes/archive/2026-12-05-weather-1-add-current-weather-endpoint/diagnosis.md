# Diagnosis — WEATHER-1: endpoint de clima actual

> Fase 2 · modo `diagnose` (nivel **full**) · carril **feature** · rama base analizada: `develop` (`034d6ea`).
> El código de la rama de trabajo `WEATHER-1/add-current-weather-endpoint` es idéntico a `develop` (`git diff develop -- src pom.xml mule-artifact.json README.md` vacío); todas las citas `archivo:línea` refieren a `develop`.
> Niveles de confianza: `[verificado]` visto en código · `[inferido]` deducido o según documentación, no ejecutado · `[decidido: gate 3]` resuelto por la persona en el gate 3 · `[verificar en fase N]` comprobación técnica pendiente de la fase indicada (no es una decisión).
> Este diagnóstico agregó Q9 y Q10. Q1–Q10 y el formato de `timestamp` fueron resueltos en el gate 3 (ver §8 "Decisiones (gate 3, tomas, 2026-12-04)").

## 1. Origen y destino de los datos

| Punto | Hoy (develop) | Con el cambio |
|---|---|---|
| Origen | Cliente HTTP → listener `httpListenerConfig` en `0.0.0.0:${http.port}` (`src/main/mule/global.xml:11-13`), `http.port: "8081"` (`src/main/resources/properties/app-config.yaml:5`) `[verificado]` | Mismo listener; nuevo path `/api/weather/current`, query param `city` (en Mule: `attributes.queryParams.city`) `[inferido]` |
| Formato de entrada | `GET` sin cuerpo (`src/main/mule/health.xml:10`, `allowedMethods="GET"`) `[verificado]` | `GET` sin cuerpo; `city` como string (ausente → `null`, `?city=` → `""`) `[inferido]` |
| Datos | Properties `app.name` / `app.version` (`app-config.yaml:1-3`) leídas con `p()` (`health.xml:11`) `[verificado]` | Dataset mock empaquetado en la app (D2 de `design.md`); **no** hay sistema externo `[verificado: pom.xml:50-71 sólo declara HTTP connector y MUnit]` |
| Destino | Respuesta HTTP JSON `{status, app, version}` (`health.xml:11`) `[verificado]` | Respuesta HTTP JSON con el clima (forma: Q1) o error JSON (Q3/Q4) |

No existen sistemas destino ni de terceros: no hay `http:request-config`, conectores de BD, colas ni credenciales en el proyecto (`pom.xml:50-71`, `global.xml:1-14`) `[verificado]`.

## 2. Flujo actual

- **Único flujo**: `get-health-flow` (`src/main/mule/health.xml:9-12`): `http:listener` (`path="/api/health"`, `allowedMethods="GET"`, línea 10) → `set-payload` con DataWeave inline `output application/json` (línea 11). Sin loggers, sin variables, sin sub-flows `[verificado]`.
- **Configuración global** (`src/main/mule/global.xml`): `configuration-properties` de `properties/app-config.yaml` (línea 9) y `http:listener-config name="httpListenerConfig"` (líneas 11-13). No hay `<configuration defaultErrorHandler-ref>` ni `error-handler` global (líneas 1-14) `[verificado]`.
- **Properties**: un único archivo común `app-config.yaml` con `app.name`, `app.version` y `http.port` (líneas 1-5). No hay archivos por entorno ni secure properties `[verificado]`. No existe ninguna property de categoría de log (relevante para Q10) `[verificado]`.
- **Recursos**: no existen `src/main/resources/api/` (sin RAML/OAS), `src/main/resources/dwl/` ni `src/main/resources/mock/` (listado de `git ls-tree -r develop`) `[verificado]`.
- **Artefacto**: `mule-artifact.json:2-3` → `minMuleVersion 4.9.0`, Java 17 `[verificado]`; `pom.xml:13` → runtime `4.9.0` `[verificado]`.
- **Documentación**: `README.md:1-4` **existe** y documenta sólo `GET /api/health` `[verificado]`. Esto contradice `proposal.md` (Impact) y la tarea 3.1 de fase 1, que decían que no había README → corregido en este diagnóstico.

## 3. Errores: qué pasa hoy

- `get-health-flow` no tiene `error-handler` (`health.xml:9-12`) y la app no define handler por defecto (`global.xml:1-14`) → ante cualquier error rige el handler por defecto del runtime y el listener responde con su `error-response` por defecto `[inferido: https://docs.mulesoft.com/mule-runtime/latest/error-handling, https://docs.mulesoft.com/http-connector/latest/http-listener-ref]`. La regla estática `ERR-001` (major) ya fallaría hoy sobre develop `[inferido: quality-rules.json, regla ERR-001]`.
- Un método distinto de `GET` sobre un path con `allowedMethods="GET"` lo rechaza el propio listener con 405 y cuerpo no JSON `[inferido: http-listener-ref]`. Aplica igual al recurso nuevo; la spec no lo cubre (no se pidió) → ver riesgo R5.
- No hay reintentos ni reconexiones porque no hay sistemas externos `[verificado]`.

## 4. Puntos de extensión (feature)

1. **Nuevo archivo de flujos** `src/main/mule/weather.xml` reutilizando `httpListenerConfig` (`global.xml:11`), como hace `health.xml:10`. No hace falta tocar `global.xml` ni `app-config.yaml` con la opción elegida en el gate 3 (D1, listener simple) `[verificado]`.
2. **Dataset mock** como recurso del classpath (`src/main/resources/mock/current-weather.json`), leído con `readUrl("classpath://…", "application/json")` `[inferido: https://docs.mulesoft.com/dataweave/latest/dw-core-functions-readurl]`.
3. **DataWeave en `.dwl`**: la búsqueda/normalización y el cuerpo de error superan las ~5 líneas que permite `.claude/rules/mule-flows.md:31` (regla `DW-001`) → van en `src/main/resources/dwl/` (`.claude/rules/dataweave.md:10`). Fase 1 no lo contemplaba → **agregado a tasks**.
4. **Status HTTP**: el listener permite fijar `statusCode` con expresión en `http:response` y `http:error-response` (p. ej. desde una variable) `[inferido: http-listener-ref; mecanismo exacto a validar en fase 4]`.
5. **Logging**: `.claude/rules/mule-flows.md:25-27` exige logger al inicio y fin de cada flujo de entrada con `correlationId` y `category`. `health.xml` no lo cumple y fase 1 no lo planificó → **agregado a tasks**; categoría = property existente `app.name` (Q10, `[decidido: gate 3]`).

## 5. Impacto

### Archivos afectados (opción elegida en el gate 3)
| Archivo | Acción | Motivo |
|---|---|---|
| `src/main/mule/weather.xml` | nuevo | flujo `get-current-weather-flow` + `error-handler` local |
| `src/main/resources/mock/current-weather.json` | nuevo | dataset mock (Q1, Q7) |
| `src/main/resources/dwl/get-current-weather.dwl` | nuevo | normalización de `city` + búsqueda en el dataset (DW-001) |
| `src/main/resources/dwl/error-response.dwl` | nuevo | cuerpo `{ code, message, correlationId, timestamp }` (Q3/Q4, ERR-003) |
| `src/test/munit/weather-test-suite.xml` | nuevo | un test por escenario (`.claude/rules/munit.md:10-12`) |
| `README.md` | modificar | agregar el endpoint (hoy sólo documenta health, `README.md:4`) |

Sin cambios: `global.xml`, `health.xml`, `app-config.yaml` (Q10 reutiliza `app.name`, sin properties nuevas), `pom.xml`, `mule-artifact.json` `[verificado contra el plan]`.

### Dependencias / pom
- **Opción por defecto (listener simple)**: **no requiere dependencias nuevas**. `mule-http-connector` 1.10.4 ya está (`pom.xml:16,51-56`); `readUrl` y DataWeave son del core; MUnit runner/tools 3.4.0 ya están (`pom.xml:15,57-70`) `[verificado]`. Si los tests usan `http:request` contra el listener (Q9 opción A), también los cubre el mismo HTTP connector.
- **Alternativa APIkit (Q5)**: requiere `mule-apikit-module`, que **no está en el baseline** del equipo (`~/dev/mulesoft-agents/config/dependency-baseline.example.json`, `connectors` sólo lista HTTP y DB) → pasaría por `mulesoft-dependency-auditor` y por el gate de dependencias, más spec RAML/OAS en `src/main/resources/api/` y router/handler APIkit `[verificado: baseline]`.
- Observación fuera de alcance: el baseline no fija versión validada del HTTP connector (`"<version-validada>"`), así que `1.10.4` (`pom.xml:16`) no se puede contrastar sin el auditor `[verificar con el auditor de dependencias si se abre esa fase; fuera de alcance]`.

### Consumidores
- `GET /api/health` no cambia (`health.xml:9-12`). No hay consumidores conocidos del recurso nuevo (Q8). El cambio es aditivo: **no** altera contratos existentes.

### Cobertura MUnit actual
- Una sola suite, `src/test/munit/health-test-suite.xml`, con un test (`get-health-returns-up`, líneas 12-20) que invoca `get-health-flow` con `flow-ref` (línea 14) y valida `status` y `version` (líneas 17-18) `[verificado]`.
- `get-health-flow` tiene un único procesador (`set-payload`, `health.xml:11`) que el test ejecuta → cobertura de aplicación actual ≈ 100 % `[inferido: no se ejecutó Maven en esta fase para no consumir el presupuesto de iteraciones del change; se mide en la fase 6]`.
- Umbral del build: `requiredApplicationCoverage` 80 con `failBuild` (`pom.xml:39-42`); el perfil pide 90 % en flujos cambiados (`.mule-agents/project-profile.json:35`) `[verificado]`. Con un solo flujo previo, **cualquier procesador no cubierto del flujo nuevo impacta directamente** en el porcentaje de aplicación.
- Hallazgo previo (fuera de alcance): el test de health no sigue el naming `<flujo>-<escenario>-test` (`.claude/rules/munit.md:11`).

## 6. Opciones (la decisión es del gate 3)

### D1 — Exposición del recurso (Q5)
| Opción | Descripción | Riesgos |
|---|---|---|
| **A (elegida en el gate 3)** | Listener simple con `httpListenerConfig`, igual que `health.xml:10` | Sin contrato RAML/OAS formal; validación de `city` a mano |
| B | APIkit con spec en `src/main/resources/api/` | Dependencia fuera del baseline (gate de dependencias); convivencia con `/api/health` fuera del router; más archivos y regeneración de flujos |

### D3 — Estrategia de error y de test (nueva **Q9**)
La spec exige verificar **status HTTP + cuerpo** en cada escenario de error (1:1 con MUnit, `.claude/rules/openspec.md:10`). Con `flow-ref` (patrón actual, `health-test-suite.xml:14`) no se ejecuta la respuesta del listener, y con `on-error-propagate` el test sólo puede declarar `expectedErrorType` (skill `munit-patterns`, `references/munit-syntax-verified.md`), sin ver el status ni el cuerpo.

| Opción | Error handler | Cómo se testea | Riesgos |
|---|---|---|---|
| **A (elegida en el gate 3)** | `on-error-propagate` por tipo `APP:*`; status desde una variable en `http:error-response` | Tests MUnit que llaman al listener con `http:request` a `localhost:${http.port}` (config de request **sólo en la suite de test**) y validan status, `Content-Type` y cuerpo | Requiere `http:request-config` de test `[verificar en fase 5: si CFG-001/STR-001 aplican sólo a src/main]`; que la cobertura cuente procesadores ejecutados vía listener `[inferido]`; que el cuerpo armado en el handler llegue a `http:error-response` `[verificar en fase 4]` |
| B | `on-error-continue` por tipo `APP:*` que arma el cuerpo y fija `vars.httpStatus`; `http:response statusCode` desde la variable | Tests con `flow-ref` + `munit:set-event` (attributes con `queryParams`) que validan payload y `vars.httpStatus` | No ejecuta el mapeo real del listener (el status se valida indirectamente); el flujo termina "OK" para monitoreo; la matriz de `mule-error-handling/references/examples.md:12` sugiere propagate para validación, aunque `.claude/rules/mule-flows.md:20` admite continue cuando se responde explícitamente |

Recomendación: **A**, porque verifica el contrato HTTP real que describe la spec y respeta la matriz de la skill. B es más simple si se prefiere mantener el estilo `flow-ref` actual.

## 7. Riesgos

- **R1** Forma del JSON (Q1) o regla de identificación de ciudad (Q2) cambian en el gate 3 → afecta dataset, `.dwl`, aserciones y README.
- **R2** Cobertura: con un solo flujo previo (`health.xml:9-12`), ramas sin test del flujo nuevo pueden bajar la cobertura de aplicación por debajo de 80 % (`pom.xml:42`) y del 90 % por flujo cambiado → un test por escenario incluidas las ramas de error.
- **R3** `ERR-001` ya falla en develop (`global.xml:1-14`); la calidad estática (fase 5) lo reportará aunque este change no lo empeore → decidir en Q6 (excepción con `govern.mjs except` o ticket aparte).
- **R4** `timestamp` del error: `.claude/rules/dataweave.md:13` exige formato y zona horaria explícitos → ISO-8601 UTC (p. ej. `2026-12-04T15:30:00Z`) `[decidido: gate 3]`.
- **R5** Métodos distintos de `GET` y paths con barra final responden con el comportamiento por defecto del listener (405/404 sin JSON) `[inferido]`. No está pedido; si se quiere controlar, es un requisito nuevo.
- **R6** Query param repetido (`?city=a&city=b`): `attributes.queryParams.city` devuelve un solo valor `[inferido]`; no está en la spec.

## 8. Decisiones (gate 3, tomas, 2026-12-04)

Registradas en `.mule-agents/governance/WEATHER-1.json` (`gates[phase=3]`).

- **Q1–Q8** `[decidido: gate 3]`: se aceptan las opciones por defecto de `proposal.md` (tabla "Decisiones").
- **Q9** `[decidido: gate 3]`: opción **A** — `on-error-propagate`; MUnit invoca el listener con un `http:request` de test y verifica status y cuerpo.
- **Q10** `[decidido: gate 3]`: `category` de los loggers = property existente `app.name` (`app-config.yaml:2`); sin properties nuevas.
- **`timestamp`** del cuerpo de error (R4) `[decidido: gate 3]`: ISO-8601 en UTC (p. ej. `2026-12-04T15:30:00Z`).

Quedan sólo comprobaciones técnicas de implementación (no decisiones): mecanismo de `statusCode` en `http:error-response` (fase 4), alcance de `CFG-001`/`STR-001` sobre la config de test (fase 5) y cobertura vía listener (fase 6).

## 9. Carril

Se mantiene **feature**: el cambio es aditivo, no modifica `GET /api/health` ni la configuración del listener, y no agrega dependencias. El gate 3 confirmó listener simple (Q5), por lo que no hay gate de dependencias; `health` y el listener compartido no se modifican.
