# Diagnóstico — WEATHER-2: endpoint de pronóstico

> Fase 2 (`diagnose`, nivel **full**) · Ticket **WEATHER-2** · Change `weather-2-add-weather-forecast-endpoint` · Carril **feature**
> Base analizada: `develop` @ `53bfcfd` (la rama de trabajo sólo difiere en `.claude/rules/munit.md`, `git diff develop --stat`).
> Confianza: `[verificado]` (visto en código, en el artefacto del conector o en docs oficiales), `[inferido]`, `[confirmar]`.
> Las opciones se deciden en el **gate 3**; este documento no aprueba nada.

## 1. Origen y destino

| | Hoy (`develop`) | Con el cambio |
|---|---|---|
| Origen | Cliente HTTP → `httpListenerConfig` en `0.0.0.0:${http.port}` (`src/main/mule/global.xml:11-13`), `http.port: "8081"` (`src/main/resources/properties/app-config.yaml:4-5`) `[verificado]` | Mismo listener, path nuevo `/api/weather/forecast`, query params `city` y `days` |
| Datos | Dataset `mock/current-weather.json` leído con `readUrl` (`src/main/resources/dwl/get-current-weather.dwl:4`) `[verificado]` | Dataset nuevo de ciudades (Q4) + respuesta de Open-Meteo |
| Destino | Sólo la respuesta HTTP JSON al cliente; **no hay ninguna llamada saliente**: no existe `http:request-config` en `src/main/mule/**` (`global.xml:1-14`, `weather.xml:1-84`, `health.xml:1-13`) `[verificado]` | Primera llamada saliente: `GET https://api.open-meteo.com/v1/forecast` (HTTPS, sin API key) |

Formato del backend: verificado en fase 1 contra https://open-meteo.com/en/docs y con una llamada real (`proposal.md` → Verificación). En este diagnóstico se repitió **una** llamada (sólo para la prueba de TLS de §6), con respuesta HTTP 200 `[verificado]`.

## 2. Flujo actual (lo que el cambio toma como patrón)

- `get-current-weather-flow` (`src/main/mule/weather.xml:12-75`): listener con `http:error-response` que toma `vars.httpStatus` / `vars.errorBody` (`:14-17`) → logger de inicio con `correlationId` (`:20-21`) → `choice` + `raise-error APP:CITY_REQUIRED` si `isBlank(attributes.queryParams.city)` (`:23-27`) → `flow-ref` a `find-current-weather-sub-flow` (`:29`, `:77-83`) → `raise-error APP:CITY_NOT_FOUND` si el resultado está vacío (`:31-35`) → logger de fin (`:37-38`) `[verificado]`.
- `get-health-flow` (`src/main/mule/health.xml:9-12`): sin logger ni handler `[verificado]`.
- Configuración: un único `configuration-properties` (`global.xml:9`) y un único YAML con `app.name`, `app.version`, `http.port` (`app-config.yaml:1-5`). No hay `<configuration defaultResponseTimeout>` ni `defaultErrorHandler-ref` (`global.xml:1-14`) `[verificado]`.
- Dependencias: `mule-http-connector` **1.10.4** (`pom.xml:16`, `:52-57`), MUnit 3.7.5 con runtime de tests 4.9.24 (`pom.xml:14-15`, `:27-47`), runtime de la app 4.9.22 (`pom.xml:12`), `minMuleVersion` 4.9.0 y Java 17 (`mule-artifact.json:2-5`) `[verificado]`.
- Tests: `health-test-suite.xml` (1 test, `flow-ref`) y `weather-test-suite.xml` (8 tests vía listener con `weatherTestRequestConfig`, `src/test/munit/weather-test-suite.xml:16-18`). El test `get-current-weather-flow-no-external-calls-test` (`:179-200`) verifica `http:request` `times="0"` excluyendo sólo la config del test `[verificado]`.

## 3. Errores hoy

- `get-current-weather-flow`: `APP:CITY_REQUIRED` → 400, `APP:CITY_NOT_FOUND` → 404 con `dwl/error-response.dwl`; catch-all → 500 con `dwl/internal-error-response.dwl` (`weather.xml:40-74`) `[verificado]`.
- `dwl/error-response.dwl:5-6` expone `error.description`: sirve para `APP:*` (descripción propia), **no** para errores `HTTP:*`. El conector arma la descripción de los errores de status como `HTTP <método> on resource '<URL completa>' failed with status code <n>.` y la de transporte con la URL y el mensaje de la excepción (`HttpErrorMessageGenerator.createFrom`, clases del jar `mule-http-connector-1.10.4-mule-plugin.jar`) `[verificado en bytecode]`: usar `error-response.dwl` para 502/504 filtraría host, URL y coordenadas → confirma D6 (cuerpo con `message` fijo) y la regla `ERR-003` (skill `mule-static-checks`).
- No hay manejo de errores de sistemas externos porque no existen llamadas salientes; el README lo declara "No aplica" (`README.md:91`) y "Servicios externos: Ninguno" (`README.md:22`) `[verificado]` → se actualiza en la tarea 6.1.
- Sin handler global (`ERR-001`) ni host parametrizado del listener (`CFG-001`, `global.xml:12`): preexistentes, fuera de alcance (igual que WEATHER-1).

## 4. Puntos de extensión

1. **Archivo nuevo de flujos** `src/main/mule/forecast.xml` reutilizando `httpListenerConfig` como `health.xml:10` y `weather.xml:13` `[verificado]`. No requiere tocar `weather.xml`.
2. **`http:request-config` en `global.xml`** (regla `STR-001`: configs globales en `global.xml`) con `protocol`/`host`/`port`/`basePath` por property (regla `CFG-001`) `[verificado: quality-rules.json]`.
3. **Properties nuevas** en `app-config.yaml` (hoy sólo `app.*` y `http.port`, `:1-5`).
4. **Dataset nuevo** `mock/cities.json`: confirmado que **no** puede reutilizarse `mock/current-weather.json`, porque `get-current-weather.dwl:6` devuelve `dataset[cityKey]` completo `[verificado]` (Q4 del proposal).
5. **Normalización de `city`** reutilizable como criterio (`get-current-weather.dwl:3`: `lower(trim(... default ""))`) `[verificado]`.

## 5. HTTP connector 1.10.4: soporte de lo que el change necesita

Fuentes: referencia https://docs.mulesoft.com/http-connector/latest/http-documentation (consultada 2026-12-07; documenta la última versión) y el artefacto local `~/.m2/repository/org/mule/connectors/mule-http-connector/1.10.4/` (descripciones `META-INF/http-extension-descriptions.xml` y enum `org.mule.extension.http.api.error.HttpError`).

| Necesidad | Soporte en 1.10.4 | Confianza |
|---|---|---|
| Response timeout | Parámetro `responseTimeout` en `http:request-config` y en la operación `http:request` (ms). Sin valor: hereda `defaultResponseTimeout` global, **10000 ms** por defecto (docs, sección Request Configuration → Response Timeout). Presente en `http-extension-descriptions.xml` de 1.10.4 (config y operación) | `[verificado]` |
| `HTTP:TIMEOUT` | Existe; el requester lo lanza cuando la causa es `java.util.concurrent.TimeoutException`; cualquier otra falla de transporte se lanza como `HTTP:CONNECTIVITY` (`HttpRequester`, bytecode 1.10.4). `HTTP:TIMEOUT` **no** hereda de `MULE:CONNECTIVITY` (sin padre en el enum); `HTTP:CONNECTIVITY` sí | `[verificado en bytecode]` |
| `HTTP:CONNECTIVITY` | Existe (docs, Request → Throws). Incluye fallas de TLS (handshake/certificado no confiable), porque no son `TimeoutException` → con el mapeo propuesto terminarían en **502** | `[verificado en bytecode]` |
| 5xx tipados | `HTTP:INTERNAL_SERVER_ERROR` (500), `HTTP:BAD_GATEWAY` (502), `HTTP:SERVICE_UNAVAILABLE` (503), `HTTP:GATEWAY_TIMEOUT` (504) (docs, Request → Throws; enum 1.10.4) | `[verificado]` |
| 5xx no tipados (501, 505, 507…) | `HttpError.getErrorByCode` no tiene entrada → el validador lanza `ResponseValidatorException` sin tipo HTTP (bytecode `RangeStatusCodeValidator`) → con un catch-all caen en **500** `INTERNAL_ERROR` | `[inferido]` (tipo Mule resultante, probablemente `MULE:UNKNOWN`, sin verificar) → Q19 |
| 4xx / 429 | `HTTP:BAD_REQUEST`, `HTTP:TOO_MANY_REQUESTS`, etc. existen (docs) | `[verificado]` |
| HTTPS sin `tls:context` | "If not tls:context is defined then the default JVM certificates are used to establish communication" (docs, Request Connection → Protocol; misma frase en el descriptor de 1.10.4) | `[verificado]` |
| Puerto por defecto | 443 con HTTPS (docs, Request Connection → Port) | `[verificado]` |
| Mock de errores en MUnit | `mock-when processor="http:request"` filtrado por `config-ref` con `then-return` + `error typeId` `HTTP:CONNECTIVITY`, y `on-error` por tipo `HTTP:*` en el flujo: ejemplo oficial en https://docs.mulesoft.com/munit/latest/mock-event-processor (sección Mock Errors); sintaxis también en la skill `munit-patterns` (`references/munit-syntax-verified.md:50-66`) | `[verificado]` |

**Conclusión: no hace falta ninguna dependencia nueva ni cambio de versión** para este change `[verificado]`. Compatibilidad: el descriptor de 1.10.4 declara `minMuleVersion` 4.1.1 y el smoke corrió sobre el runtime de tests 4.9.24 con Java 17.0.11 (§8).

Observaciones de versiones posteriores (no bloqueantes; https://docs.mulesoft.com/release-notes/connector/connector-http):
- 1.12.0: "The Response Timeout and the connection pool acquisition timeout no longer conflict" (W-23131874).
- 1.12.2: "no longer reports TLS handshake errors when the remote server closes an HTTPS connection" (W-24059146).
Ninguna afecta el comportamiento especificado con `maxConnections` por defecto y una sola request por evento `[inferido]`. Si el equipo quiere alinearlas, va en **una sola propuesta conjunta** del `mulesoft-dependency-auditor` (HTTP connector + runtime de tests + MUnit + mule-maven-plugin) en el ticket de baseline ya fuera de alcance (`proposal.md` → Fuera de alcance). **No se propone para WEATHER-2.**

Comportamiento adicional del conector a tener en cuenta (no documentado en la referencia; visto en bytecode 1.10.4): si una conexión del pool fue cerrada por el servidor ("Remotely closed"), el requester **reenvía** las requests idempotentes (GET) según `mule.http.client.maxRetries` (`HttpRequester.shouldRetryRemotelyClosed`) `[verificado en bytecode]`. No es un reintento funcional ante 5xx/timeout, así que no contradice Q12, pero se documenta.

## 6. Verificación de Q15 (TLS con truststore por defecto)

- Doc: sin `tls:context`, el requester HTTPS usa los certificados por defecto de la JVM (§5) `[verificado]`.
- Cadena servida por `api.open-meteo.com:443` (2026-12-07, `openssl s_client`): `*.open-meteo.com` ← Let's Encrypt `YE1` ← ISRG `Root YE` ← cross-sign `ISRG Root X2` ← cross-sign `ISRG Root X1`; TLS 1.3 `[verificado]`.
- `cacerts` del JDK 17.0.11-tem contiene `ISRG Root X1` y `ISRG Root X2` (`keytool -list -cacerts`) `[verificado]`.
- Handshake real con `HttpsURLConnection` del mismo JDK, sin truststore propio, contra `/v1/forecast`: **HTTP 200**, cadena validada hasta `ISRG Root X2` `[verificado]`.
- **Conclusión**: Q15 pasa de `[inferido]` a `[verificado]` para el JDK local. No hace falta `tls:context`; además, `tls:context insecure="true"` está prohibido (`SEC-002`, blocker).
- Pendiente `[confirmar]`: el JDK/truststore del entorno de despliegue (debe incluir ISRG Root X1 o X2) y si hay un proxy corporativo con inspección TLS (necesitaría `proxyConfig` y/o truststore propio). Si falla, el error es `HTTP:CONNECTIVITY` → 502.

## 7. Impacto

| Elemento | Impacto | Confianza |
|---|---|---|
| `src/main/mule/forecast.xml` | nuevo | — |
| `src/main/mule/global.xml` | +1 `http:request-config`; listener y `configuration-properties` sin cambios | `[verificado]` |
| `src/main/resources/properties/app-config.yaml` | +5 claves `forecast.backend.*` | `[verificado]` |
| `src/main/resources/mock/cities.json`, `dwl/*.dwl` nuevos | nuevos; los `.dwl` existentes sin cambios | `[verificado]` |
| `src/test/munit/forecast-test-suite.xml`, `src/test/resources/forecast/*` | nuevos | — |
| `weather.xml`, `health.xml`, `current-weather.json`, suites existentes | sin cambios | `[verificado]` |
| `get-current-weather-flow-no-external-calls-test` | sigue válido: sólo ejecuta `/current` y el filtro excluye únicamente `weatherTestRequestConfig` (`weather-test-suite.xml:194-198`); la `http:request` del backend no se ejecuta en ese test | `[inferido]`, lo confirma la regresión de la tarea 5.5 |
| Requisito "Sin dependencias de sistemas externos" de `current-weather` | Habla de "la consulta" (`openspec/specs/current-weather/spec.md:66-72`), no de la aplicación → no se modifica | `[verificado]` |
| `README.md`, `postman/weather-api.postman_collection.json` | actualizar `README.md:22`, `:91`, tabla de properties (`:98-107`); la colección tiene `Health` y `Weather - current` y la variable `baseUrl` | `[verificado]` |
| Cobertura | La app pasa de 3 a 4+ flujos/sub-flows; `failBuild=true` al 80 % (`pom.xml:40-45`). Una corrida focalizada falla por cobertura (visto en el smoke) | `[verificado]` |
| Contrato | Sólo agrega un recurso; ningún consumidor existente afectado → **carril feature correcto**, no hace falta subir a `breaking` | `[verificado]` |
| Dependencias | ninguna | `[verificado]` |

## 8. Smoke de toolchain

- `toolchain-resolver`: Java 17.0.11 (`/Users/sexto/.sdkman/candidates/java/17.0.11-tem`), Maven 3.9.15, Node 24.22.3, OpenSpec 2.2.0 → `ok: true`. Recomendación: hay OpenSpec **2.3.0**; actualizar con confirmación (`npm install -g @fission-ai/openspec@latest` y `openspec update`).
- `run-budgeted.mjs --label smoke -- mvn -o test -Dmunit.test=health-test-suite.xml` → exit 1 (comando), log `.mule-agents/runs/weather-2-add-weather-forecast-endpoint/smoke-log-01.txt`:
  - Runtime de tests `MULE_EE 4.9.24` levantó (`:58`).
  - `>> health-test-suite.xml test result: Tests: 1, Errors: 0, Failures: 0, Skipped: 0` (`:104`) → **suite en verde**.
  - Única falla: `Application coverage is below defined limit. Required: 80.0% - Current: 07.69%` (`:100`) → esperable en corrida focalizada; **no cuenta**.
- **Resultado: toolchain OK, sin bloqueantes.** No se recomienda propuesta de dependencias.

## 9. Opciones

### Mapeo de errores del backend (D6)
| Opción | Descripción | Riesgos |
|---|---|---|
| **A (recomendada)** | `on-error-propagate type="HTTP:TIMEOUT"` → 504 y `on-error-propagate type="HTTP:CONNECTIVITY, HTTP:INTERNAL_SERVER_ERROR, HTTP:BAD_GATEWAY, HTTP:SERVICE_UNAVAILABLE, HTTP:GATEWAY_TIMEOUT"` → 502 en el handler del flujo; catch-all 500 | Patrón exacto del ejemplo oficial de MUnit (mock de `http:request` con `HTTP:CONNECTIVITY` + `on-error` por tipo); el handler mezcla tipos `APP:*` y `HTTP:*` |
| B | `error-mapping` en el `http:request` hacia `APP:BACKEND_TIMEOUT` / `APP:BACKEND_UNAVAILABLE` y handler sólo con `APP:*` (skill `mule-error-handling`, `references/examples.md:34-41`) | No está verificado que un error devuelto por `mock-when` pase por el `error-mapping` del procesador mockeado `[confirmar]`; si no pasa, los tests 502/504 no probarían el camino real |

### Verificación de los parámetros enviados al backend (D7)
`verify-call` con `with-attribute` compara atributos del procesador (`official/verify-event-processor.adoc:10-17`); los query params son un elemento hijo con expresión, no un atributo, así que no se pueden afirmar los **valores evaluados** con `verify-call` `[inferido]`.
| Opción | Descripción | Riesgos |
|---|---|---|
| **A (recomendada)** | Armar los query params en una variable (p. ej. `vars.forecastQueryParams`, nombre [confirmar]) con un `.dwl` y usarla en `http:query-params`; el test usa `munit-tools:spy` (antes de la llamada) o un `assert-that` tras el mock sobre esa variable (sintaxis de `official/spy-event-processor.adoc`) | Agrega una variable; la verificación es sobre lo que se pasa al conector, no sobre el wire |
| B | Validar sólo `verify-call times="1"` con `config-ref`/`path` y dejar los valores a la revisión estática | El escenario "Parámetros enviados al backend" no quedaría 1:1 con un test |

### Ubicación (Q14)
Se mantiene la recomendación de `design.md` D1 (archivo `forecast.xml`, config en `global.xml`) — coincide con `STR-001` y no toca `weather.xml`.

## 10. Correcciones y verificaciones sobre Q1–Q16

| # | Estado tras el diagnóstico |
|---|---|
| Q1 | Sin cambios; criterio de `isBlank` verificado en `weather.xml:24` y normalización en `get-current-weather.dwl:3` `[verificado]`. |
| Q2 | `attributes.queryParams.days` = `""` cuando llega `days=` y ausente cuando no viene `[inferido]`; lo prueba el test `days vacío` (tarea 5.3). Sin cambios en el default. |
| Q3 | Sin cambios. |
| Q4 | Confirmado `[verificado]`: reutilizar `current-weather.json` cambiaría `/current` (`get-current-weather.dwl:6`). |
| Q5–Q8 | Sin cambios (fuera del alcance de la verificación de código). |
| Q9 | Precisión: sin `responseTimeout`, el conector usaría 10000 ms (`defaultResponseTimeout`; `global.xml` no lo define) `[verificado]`; el default propuesto de 5000 ms sigue pendiente de confirmar. `responseTimeout` se puede poner en la config o en la operación; se recomienda en la **config** (un solo lugar) `[confirmar]`. |
| Q10 | Tipos verificados en docs y en el enum de 1.10.4. Precisiones: (a) fallas TLS → `HTTP:CONNECTIVITY` → 502; (b) 5xx sin tipo (501, 505…) → catch-all 500 `[inferido]` (Q19); (c) `HTTP:RETRY_EXHAUSTED` sólo aparece con estrategia de reconexión, que no se configura. 429 → 500 sigue a decidir. |
| Q11 | Sin cambios. |
| Q12 | Precisión: además de "sin reintentos propios", el conector reenvía GET ante "Remotely closed" en conexiones reutilizadas (§5) `[verificado en bytecode]`. No requiere cambio. |
| Q13 | Sin cambios (decisión de la persona). |
| Q14 | Confirmada por `STR-001`/`CFG-001`. |
| **Q15** | **Corrección: pasa a `[verificado]`** para el JDK local (§6). Queda `[confirmar]` el truststore del entorno de despliegue y proxies con inspección TLS. |
| Q16 | Sin cambios; puntos exactos del README identificados (§7). |

### Preguntas nuevas
| # | Pregunta | Default propuesto | Confianza |
|---|---|---|---|
| Q17 | ¿Se envía el `correlationId` al backend? `sendCorrelationId` tiene default `AUTO` en config y operación (docs, Request Configuration → Send Correlation Id) | `NEVER` hacia un tercero público; los logs propios ya llevan el `correlationId` | propuesta [confirmar] |
| Q18 | ¿Cómo se verifican los query params enviados? (§9, D7) | Opción A: variable + `spy` | propuesta [confirmar] |
| Q19 | 5xx del backend sin tipo HTTP (501, 505, …) | Quedan en 500 `INTERNAL_ERROR` (catch-all); alternativa: `success-status-code-validator`/`failure-status-code-validator` en el `http:request` para tratarlos como 502 | propuesta [confirmar] |
| Q20 | Mecanismo de mapeo de errores (§9, D6) | Opción A: `on-error-propagate` por tipo `HTTP:*` | propuesta [confirmar] |
| Q21 | Salida HTTPS a `api.open-meteo.com:443` en los entornos (truststore, proxy, firewall) | Se confirma antes del gate 9 | [confirmar] — persona |

## 11. Riesgos

| # | Riesgo | Mitigación |
|---|---|---|
| R1 | Free API sin SLA, no comercial, con cuotas (Q13) | 502/504 controlados; decisión de la persona |
| R2 | Filtrar host/URL/coordenadas en errores (`error.description`, §3) | `message` fijo (D6); revisión `ERR-003` en fase 5 y tests que verifican que `message` no contiene host |
| R3 | MUnit saliendo a la red | Todo `http:request` del backend mockeado por `config-ref`; con la config HTTPS presente la app arranca sin conectarse porque la estrategia de reconexión no bloquea el despliegue por defecto `[inferido]` → se confirma corriendo la suite **offline** en fase 6 |
| R4 | Truststore/proxy del entorno de despliegue (§6, Q21) | Confirmar antes del gate 9 |
| R5 | Cobertura de la app < 80 % si la suite nueva no cubre handlers 502/504 | Un test por handler (tareas 5.3–5.4) |
| R6 | Mezcla de tipos `APP:*`/`HTTP:*` en el handler (Opción A) | Aceptable; documentado en `design.md` D6 |

## 12. Nivel de confianza global
Alto para el comportamiento del conector (verificado en docs y en el artefacto 1.10.4) y para el impacto en el código existente. Medio para el entorno de despliegue (Q21) y para los detalles de MUnit marcados `[inferido]`, que se confirman en las fases 4 y 6.
