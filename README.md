# weather-api

> Versión **1.0.0** 🔎 (pom.xml:7 y app-config.yaml:3, en sincronía) · Última actualización: 2026-12-05 · Generado por `mulesoft-functional-doc` (revisar marcas de confianza)
> Leyenda: ✅ Verificado · 🔎 Inferido · ❓ Por confirmar
> Estado del change `weather-1-add-current-weather-endpoint` (ticket WEATHER-1): aprobado en el gate 8 por tomas (2026-12-05). Commiteado en la rama `WEATHER-1/add-current-weather-endpoint`; release candidate `v1.0.0-rc.1` (tag local, sin push). Pendiente: UAT (gate 10) y archive.

Integración Mule 4.9 / Java 17 que expone una API HTTP. Hoy tiene dos recursos:

- `GET /api/health`: estado de la aplicación.
- `GET /api/weather/current?city=<ciudad>`: clima actual de una ciudad, con **datos mock** incluidos en la aplicación.

## Propósito ✅
Permite a los consumidores de la API consultar el clima actual de una ciudad sin depender de servicios externos. En esta versión los datos son de prueba (mock): sólo existe la ciudad Almafuerte, Córdoba, y la temperatura se expresa en grados Celsius. Fuente: `openspec/changes/weather-1-add-current-weather-endpoint/specs/current-weather/spec.md` y tests de `src/test/munit/weather-test-suite.xml`.

El health check (`GET /api/health`) ya existía antes del change. Su propósito lo marca 🔎 porque no tiene spec propia en OpenSpec, sólo un test (`get-health-returns-up`).

## Sistemas involucrados ✅
| Sistema | Rol (origen/destino) | Protocolo / conector | Notas |
|---|---|---|---|
| Cliente HTTP consumidor | Origen de las consultas | HTTP (listener `httpListenerConfig`) ✅ | Ningún consumidor conocido todavía: ❓ ver Preguntas abiertas |
| Dataset mock empaquetado en la app | Origen de los datos | Classpath (`mock/current-weather.json`) ✅ | No es un sistema externo; viaja dentro del artefacto |
| Servicios externos | Ninguno | — ✅ | La spec exige no hacer llamadas salientes (requisito "Sin dependencias de sistemas externos"; test `get-current-weather-flow-no-external-calls-test`) |

## Interfaz expuesta ✅
| Método | Recurso | Descripción | Respuestas |
|---|---|---|---|
| GET | `/api/weather/current?city=<ciudad>` | Clima actual de la ciudad indicada ✅ | 200 clima · 400 `CITY_REQUIRED` · 404 `CITY_NOT_FOUND` · 500 `INTERNAL_ERROR` ✅ |
| GET | `/api/health` | Estado, nombre y versión de la aplicación 🔎 (`src/main/mule/health.xml:9-12`) | 200 `{ "status": "UP", "app": "...", "version": "..." }` 🔎 |
| Otros métodos y rutas no definidas | — | Respuesta por defecto del listener (p. ej. 405 o 404 sin cuerpo JSON) 🔎 | ❓ La spec no lo cubre; ver Preguntas abiertas |

Puerto del listener: `${http.port}` (8081 en `src/main/resources/properties/app-config.yaml:5`) 🔎.

### GET /api/weather/current

**Request**: `GET /api/weather/current?city=<ciudad>`. Reglas de `city` ✅ (spec, requisito "Identificar la ciudad sin distinguir mayúsculas ni espacios externos"):
- No distingue mayúsculas y se ignoran los espacios al inicio y al final.
- La forma `Ciudad, Provincia` **no** se reconoce y devuelve 404.

**200 OK** ✅ (`GET /api/weather/current?city=Almafuerte`; también `city=%20almafuerte%20`):

```json
{
  "city": "Almafuerte",
  "region": "Córdoba",
  "country": "AR",
  "temperature": 24.5,
  "temperatureUnit": "C",
  "condition": "Parcialmente nublado",
  "humidity": 48,
  "source": "mock"
}
```

Los valores son de prueba: `source` siempre es `"mock"`. Datos de origen: `src/main/resources/mock/current-weather.json:2-11` 🔎.

## Flujos principales

### get-current-weather-flow ✅
Disparador: consulta HTTP `GET /api/weather/current` (`src/main/mule/weather.xml:12-13`).
1. Registra inicio con `correlationId` y categoría `app.name` (`weather.xml:20-21`) 🔎.
2. Valida `city`: si está ausente, vacía o sólo tiene espacios, lanza `CITY_REQUIRED` (`weather.xml:23-27`) ✅.
3. Busca la ciudad en el dataset mock (sub-flow `find-current-weather-sub-flow`, `weather.xml:77-83`) ✅.
4. Si no la encuentra, lanza `CITY_NOT_FOUND` (`weather.xml:31-35`) ✅.
5. Registra fin (`weather.xml:37-38`) 🔎.
6. Responde 200 con el clima ✅.

Resultado: 200 con el JSON del clima, o un error según la tabla de la sección siguiente.

### get-health-flow 🔎
Disparador: `GET /api/health`. Responde `{ status: "UP", app, version }` tomando `app.name` y `app.version` de las properties (`src/main/mule/health.xml:9-12`). No tiene logger ni manejo de errores propio (ver ❓ en Preguntas abiertas: ERR-001 y CFG-001 preexistentes).

## Transformaciones clave
| Transformación | Regla | Fuente | Confianza |
|---|---|---|---|
| Normalización de `city` | Se quitan espacios externos y se pasa a minúsculas antes de buscar | `src/main/resources/dwl/get-current-weather.dwl:3` | ✅ (test `get-current-weather-flow-city-normalized-test`) |
| Búsqueda en el mock | Clave normalizada; si no existe, el resultado está vacío y el flujo responde 404 | `get-current-weather.dwl:4-6`, `weather.xml:31-35` | ✅ (tests `get-current-weather-flow-happy-path-test`, `get-current-weather-flow-city-unknown-test`) |
| Cuerpo de error | `{ code, message, correlationId, timestamp }`; `timestamp` en UTC con formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, sin fracciones de segundo | `src/main/resources/dwl/error-response.dwl:4-9` | ✅ (spec + tests 400/404) |
| Cuerpo de error 500 | `message` fijo, sin detalle interno; `code` = `INTERNAL_ERROR` | `src/main/resources/dwl/internal-error-response.dwl:4-9` | ✅ `code` y ausencia de detalle (spec); 🔎 texto exacto del mensaje (el test sólo verifica que no esté vacío) |

## Manejo de errores
Todas las respuestas de error usan el mismo cuerpo `{ code, message, correlationId, timestamp }`. Las fuentes son `src/main/mule/weather.xml:40-74` y los `.dwl` indicados arriba.

| Situación | Comportamiento | Respuesta / efecto | Confianza |
|---|---|---|---|
| `city` ausente (`GET /api/weather/current` sin parámetros) | Se rechaza antes de buscar | 400, `code` = `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-missing-test`) |
| `city` vacía (`?city=`) | Se rechaza antes de buscar | 400, `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-empty-test`). 🔎 El log no muestra la query string; el envío de `city=` se confirma en el código del test |
| `city` con sólo espacios (`?city=%20%20`) | Se rechaza antes de buscar | 400, `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-blank-test`) |
| Ciudad fuera del dataset (p. ej. `Atlantis`) | No se encuentra en el mock | 404, `CITY_NOT_FOUND` | ✅ (`get-current-weather-flow-city-unknown-test`) |
| Forma `Almafuerte, Córdoba` | No se reconoce como ciudad | 404, `CITY_NOT_FOUND` | ✅ (`get-current-weather-flow-compound-city-not-found-test`) |
| Error no previsto durante la consulta | Se registra el error y se responde genérico | 500, `code` = `INTERNAL_ERROR`, `message` fijo, sin detalle interno | ✅ (`get-current-weather-flow-unexpected-error-test`; ver nota de test abajo) |
| Sistema externo caído o timeout | No aplica: la consulta no llama a servicios externos | — | 🔎 (`get-current-weather-flow-no-external-calls-test`) |
| Método distinto de GET, rutas no definidas, barra final | Respuesta por defecto del listener, sin cuerpo de error propio | ❓ no especificado | ❓ |

Nota de test: el caso de error 500 no ejecuta el flujo real. El test mockea el sub-flow de búsqueda para forzar el error (excepción `REV-MUNIT-MOCK-001` en `.mule-agents/governance/WEATHER-1.json`, aprobada por tomas). El cuerpo y el status se verifican igual que en los demás casos.

Ningún error expone trazas, nombres de clases ni detalle técnico al consumidor ✅ (spec, requisitos de 400, 404 y 500).

## Configuración por entorno
Única fuente de properties: `src/main/resources/properties/app-config.yaml` 🔎. No hay archivos por entorno (dev, uat, pro) ❓ ni secure properties 🔎. Ninguna property es sensible.

| Property | Propósito | Sensible |
|---|---|---|
| `app.name` | Nombre de la aplicación; también es la categoría de los logs del flujo nuevo (`weather.xml:20`) y del health | No 🔎 |
| `app.version` | Versión informada por `GET /api/health`; debe coincidir con el `pom.xml` | No 🔎 |
| `http.port` | Puerto del listener HTTP (8081 en el repositorio) | No 🔎 |

Por entorno: el valor de `http.port` y el host de despliegue no están definidos por entorno en el repositorio ❓. Ver Preguntas abiertas.

## Dependencias relevantes
Versiones tomadas de `pom.xml` y `mule-artifact.json`. El baseline del equipo (`dependency-baseline` de la skill `dependency-audit`) **no** fue confirmado para estas versiones; ver Preguntas abiertas.

| Componente | Versión | Dónde | Confianza |
|---|---|---|---|
| Mule runtime de la aplicación | 4.9.0 (`app.runtime`) | `pom.xml:13`, `mule-artifact.json:2` (`minMuleVersion`) | 🔎 Versión declarada; ❓ alineación con el baseline |
| Java | 17 | `mule-artifact.json:3` | 🔎 |
| mule-http-connector | 1.10.4 | `pom.xml:17`, dependencia en `pom.xml:53-57` | 🔎 ❓ no validada contra el baseline (DEP-001/DEP-002, deferido) |
| mule-maven-plugin | 4.10.3 | `pom.xml:14` | 🔎 ❓ fuera del baseline de ejemplo |
| MUnit (runner, tools y plugin) | 3.7.5 | `pom.xml:15` | 🔎 ❓ fuera del baseline de ejemplo |
| Runtime de pruebas MUnit | 4.9.24 | `pom.xml:16`, `pom.xml:40` (`runtimeVersion`) | 🔎 ❓ distinto del runtime de la aplicación (REV-RUNTIME-SPLIT-001) |

Sin conectores de bases de datos, colas ni llamadas salientes ✅ (spec, `weather.xml` no contiene conectores salientes).

## Cómo correr los tests ✅
Requisitos:
- Java 17 y Maven con acceso al repositorio local (`~/.m2`). Las versiones de plugin y MUnit están en `pom.xml`.
- Runtime Mule **4.9.24** disponible localmente para MUnit (`pom.xml:16,40`). El pedido indica que debe ser EE; el `pom.xml` sólo fija la versión, así que la edición ❓ queda por confirmar.
- Se usó el modo offline (`-o`) en la verificación del run; el repositorio local debe tener las dependencias.

Comandos (idénticos en PowerShell y zsh/bash):
```
mvn -o test
mvn -o package -DskipTests
```

`mvn -o test` ejecuta la suite MUnit y el reporte de cobertura. El build falla si la cobertura de la aplicación baja de 80 % (`pom.xml:43`, `failBuild` activo) 🔎.

Último resultado vigente (run `weather-1-add-current-weather-endpoint`, `munit-log-24.txt`): **10 de 10 tests en verde** (9 de weather, 1 de health) y **100 % de cobertura** de la aplicación ✅. Los tests de weather son: `get-current-weather-flow-happy-path-test`, `get-current-weather-flow-city-normalized-test`, `get-current-weather-flow-compound-city-not-found-test`, `get-current-weather-flow-city-missing-test`, `get-current-weather-flow-city-empty-test`, `get-current-weather-flow-city-blank-test`, `get-current-weather-flow-city-unknown-test`, `get-current-weather-flow-no-external-calls-test`, `get-current-weather-flow-unexpected-error-test`.

## Cómo correr la aplicación ❓
El repositorio no documenta cómo levantar la aplicación en un entorno compartido. Lo que sí está verificado es que el build genera el artefacto (`mvn -o package -DskipTests`, run `build-log-23.txt`) ✅. Desplegar y probar en un runtime 4.9.x no está verificado: ver "Por confirmar".

## Historial de cambios
| Versión | Change (OpenSpec) | Resumen |
|---|---|---|
| 1.0.0 | `weather-1-add-current-weather-endpoint` (WEATHER-1) | Agrega `GET /api/weather/current` con datos mock, errores 400/404/500, tests MUnit y documentación funcional. Aprobado en el gate 8 (tomas, 2026-12-05); commiteado en la rama de ticket, release candidate v1.0.0-rc.1 (tag local, sin push); pendiente UAT (gate 10) y archive. |

`GET /api/health` existía antes de este change (commit `ad60434`) y no tiene fila propia en el historial.

## Preguntas abiertas
Por confirmar. No hay tickets de seguimiento creados todavía; los identificadores que se mencionan no existen en el repositorio y deben confirmarse con el equipo.

### Por confirmar: despliegue y evidencias
- **Smoke de despliegue en runtime 4.9.x** (excepción `REV7-003`, aprobada por tomas en el gate 8 con condición). Los `exportedResources` `dw/test/*`, `MunitTools.dwl` y la stdlib de DataWeave aparecen declarados en el `mule-artifact.json` del jar pero no están físicamente en el jar (`target/weather-api-1.0.0-SNAPSHOT-mule-application.jar`). Pendiente: correr el smoke en un runtime 4.9.x (¿en UAT o antes?, ¿en qué entorno?) y el ticket [confirmar] para excluirlos. Nota: el runtime de la app es 4.9.0 y el de MUnit 4.9.24.
- **Edición del runtime de pruebas**: ¿EE o CE? El pedido dice EE; el `pom.xml` no lo especifica.
- **Sello de evidencias (REV7-006)**: la skill `evidence-contract` no sella los archivos sin trackear (`src/main/resources/dwl/`, `src/main/resources/mock/`, el change de openspec). Ticket de tooling [confirmar].

### Por confirmar: tickets de seguimiento
- **ERR-001 / CFG-001** (preexistentes en `health.xml` y `global.xml`, fuera de alcance de este change): ticket aparte [confirmar].
- **Alineación baseline/toolchain**: `REV-BASELINE-001`, `DEP-001`, `DEP-002` (mule-maven-plugin 4.10.3 y MUnit 3.7.5 fuera del baseline de ejemplo) y `REV-RUNTIME-SPLIT-001` (app 4.9.0 frente a MUnit 4.9.24). Ticket de alineación [confirmar].
- **REV7-003** (exportedResources fantasma en el jar): ticket aparte para excluirlos, junto con el smoke de despliegue [confirmar].
- **REV-TEST-HOST-001**: el host `localhost` está escrito literal en la suite de test. Ticket [confirmar].
- **Stamp de evidencias** (REV7-006 y `--overwrite-md` de `evidence.mjs write`): ticket de tooling [confirmar].

### Por confirmar: comportamiento funcional
- ¿Qué respuesta debe dar el servicio ante métodos distintos de GET, rutas no definidas o barra final? Hoy responde el listener por defecto (❓).
- ¿Qué pasa con un query param repetido (`?city=a&city=b`)? No está en la spec; hoy el flujo toma un solo valor 🔎.
- ¿Qué consumidores usan el recurso? Ninguno conocido (❓).
- ¿Cuándo se agregan más ciudades al mock y de dónde saldrán los datos reales? Hoy sólo Almafuerte, Córdoba.
- ¿Hace falta un test que verifique el texto exacto del mensaje 500? Hoy sólo se verifica que no esté vacío (opcional, no bloquea).
- ¿Cuál es el host y el entorno de despliegue? No se documentan en el repositorio (no se inventan aquí).
- Al archivar el change (gate 10), la spec se consolida en `openspec/specs/`. Hasta entonces, la spec sólo existe como delta dentro del change.

<!-- manual -->
<!-- Secciones agregadas a mano: el agente no las modifica -->
<!-- /manual -->
