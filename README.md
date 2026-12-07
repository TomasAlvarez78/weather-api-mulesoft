# weather-api

> Versión **1.1.0** ✅ (pom.xml:6 y app-config.yaml:3, en sincronía según `version.mjs status`; release y tag pendientes) · Última actualización: 2026-12-07 · Generado por `mulesoft-functional-doc` (revisar marcas de confianza)
> Leyenda: ✅ Verificado · 🔎 Inferido · ❓ Por confirmar
> Estado del change `weather-2-add-weather-forecast-endpoint` (ticket WEATHER-2, carril feature): gates 3 y 8 aprobados el 2026-12-07; código congelado. Cambios sin commit en la rama `WEATHER-2/add-weather-forecast-endpoint` (base `develop`). Pendiente: release 1.1.0 (gate 9, con la confirmación de Q21) y UAT (gate 10, incluye el override de properties por entorno). El change no está archivado: la spec de `/forecast` se consolida en `openspec/specs/` al archivar.
> Release anterior: 1.0.0 (WEATHER-1, tag `v1.0.0`).

Integración Mule 4.9 / Java 17 que expone una API HTTP con tres recursos:

- `GET /api/health`: estado de la aplicación. 🔎
- `GET /api/weather/current?city=<ciudad>`: clima actual de una ciudad, con **datos mock** incluidos en la aplicación. ✅
- `GET /api/weather/forecast?city=<ciudad>[&days=1..7]`: pronóstico diario de una ciudad, con datos de Open-Meteo. 🔎

## Propósito ✅ / 🔎
Permite a los consumidores de la API consultar el clima de una ciudad:

- ✅ `/current` devuelve el clima actual con datos de prueba (mock) incluidos en la aplicación; no depende de servicios externos. Fuente: `openspec/specs/current-weather/spec.md`.
- 🔎 `/forecast` devuelve el pronóstico diario (de 1 a 7 días, 3 por defecto) consultando la API pública de Open-Meteo. Fuente: `openspec/changes/weather-2-add-weather-forecast-endpoint/specs/weather-forecast/spec.md`. Es una delta aprobada en el gate 3, todavía no consolidada en `openspec/specs/`.

En ambos casos sólo existe la ciudad Almafuerte, Córdoba, y la temperatura se expresa en grados Celsius.

El health check (`GET /api/health`) ya existía antes de WEATHER-1. Su propósito lo marca 🔎 porque no tiene spec propia en OpenSpec, sólo un test (`get-health-returns-up`, `src/test/munit/health-test-suite.xml`).

## Sistemas involucrados ✅ / 🔎 / ❓
| Sistema | Rol (origen/destino) | Protocolo / conector | Notas |
|---|---|---|---|
| Cliente HTTP consumidor | Origen de las consultas | HTTP (listener `httpListenerConfig`, `src/main/mule/global.xml:11`) ✅ | Ningún consumidor conocido todavía: ❓ ver Preguntas abiertas |
| Dataset de clima mock | Origen de los datos de `/current` | Classpath (`mock/current-weather.json`) ✅ | No es un sistema externo; viaja dentro del artefacto |
| Dataset de ciudades | Origen de coordenadas y zona horaria de `/forecast` | Classpath (`src/main/resources/mock/cities.json`) 🔎 | Sólo Almafuerte: latitud -32.19227, longitud -64.25569, zona `America/Argentina/Cordoba`. Fuente: Geocoding API de Open-Meteo, id 3866237 (`proposal.md`, Q5) |
| Open-Meteo Forecast API (`api.open-meteo.com`, ruta `/v1/forecast`) | Destino de `/forecast` | HTTPS, `http:request` con `openMeteoRequestConfig` (`src/main/mule/global.xml:16`; llamada en `src/main/mule/forecast.xml:126`) 🔎 | API gratuita sin API key: sólo uso no comercial, sin SLA. Ver Limitaciones y Atribución. |
| Servicios externos para `/current` | Ninguno | — ✅ | Requisito "Sin dependencias de sistemas externos" (`openspec/specs/current-weather/spec.md`); test `get-current-weather-flow-no-external-calls-test` |
| Conectividad HTTPS saliente desde los entornos | Permite llegar a `api.open-meteo.com:443` | — ❓ | Pendiente Q21 (ver Preguntas abiertas) |

## Interfaz expuesta ✅ / 🔎 / ❓
| Método | Recurso | Descripción | Respuestas |
|---|---|---|---|
| GET | `/api/weather/current?city=<ciudad>` | Clima actual de la ciudad indicada ✅ | 200 clima · 400 `CITY_REQUIRED` · 404 `CITY_NOT_FOUND` · 500 `INTERNAL_ERROR` ✅ |
| GET | `/api/weather/forecast?city=<ciudad>&days=<1..7>` | Pronóstico diario de la ciudad (`days` por defecto 3) 🔎 | 200 pronóstico · 400 `CITY_REQUIRED` / `INVALID_DAYS` · 404 `CITY_NOT_FOUND` · 500 `INTERNAL_ERROR` · 502 `BACKEND_UNAVAILABLE` · 504 `BACKEND_TIMEOUT` 🔎 |
| GET | `/api/health` | Estado, nombre y versión de la aplicación 🔎 (`src/main/mule/health.xml:9-12`) | 200 `{ "status": "UP", "app": "...", "version": "..." }` 🔎 |
| Otros métodos y rutas no definidas | — | Respuesta por defecto del listener (p. ej. 405 o 404 sin cuerpo JSON) 🔎 | ❓ La spec no lo cubre; ver Preguntas abiertas |

Puerto del listener: `${http.port}` (8081 en `src/main/resources/properties/app-config.yaml:5`) 🔎. El listener escucha en `0.0.0.0` (`src/main/mule/global.xml:12`); ese host literal es un hallazgo preexistente (CFG-001) sin ticket propio todavía ❓.

### GET /api/weather/current ✅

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

### GET /api/weather/forecast 🔎

Weather data by [Open-Meteo.com](https://open-meteo.com/) (licencia CC-BY 4.0).

**Request**: `GET /api/weather/forecast?city=<ciudad>&days=<1..7>` 🔎 (delta de la spec `weather-forecast`).
- `city`: obligatorio. Mismas reglas que `/current`: no distingue mayúsculas, ignora espacios externos y `Almafuerte, Córdoba` no se reconoce (404). Ausente, vacía o sólo espacios → 400 `CITY_REQUIRED`.
- `days`: opcional, entero de 1 a 7; si no se envía, son 3 días. Vacío, sólo espacios, no numérico, decimal, `0` o `8` → 400 `INVALID_DAYS`. El backend admite hasta 16 días; este servicio limita a 7 (decisión Q2 del gate 3).
- Orden de validación: `city` → `days` → ciudad desconocida (Q3). Ninguno de estos errores llama al backend.

**200 OK** (`GET /api/weather/forecast?city=Almafuerte&days=3`; valores ilustrativos, no datos reales):

```json
{
  "city": "Almafuerte",
  "region": "Córdoba",
  "country": "AR",
  "temperatureUnit": "C",
  "source": "open-meteo",
  "days": [
    { "date": "2026-12-07", "min": 15.2, "max": 29.8, "condition": "Despejado" }
  ]
}
```

- `days` sale en el orden de fechas del backend; `date` es la fecha local de la ciudad (zona `America/Argentina/Cordoba`, Q6) 🔎.
- `min` y `max` son las temperaturas diarias tal como las devuelve el backend, sin redondeo propio. Detalle de redondeo: ❓ (Q7).
- `condition` sale de la tabla de códigos WMO de `src/main/resources/dwl/wmo_condition.dwl`, con la traducción al español aprobada en el gate 3 (Q8). Un código no listado o ausente da `"Desconocido"`.

**Llamada al backend** 🔎: una sola `GET /v1/forecast` por consulta, con `latitude`, `longitude`, `daily=temperature_2m_max,temperature_2m_min,weather_code`, `forecast_days` (igual a `days`) y `timezone` (zona de la ciudad). Sin reintentos (Q12). La forma de la respuesta y el error 400 del backend se verificaron a mano el 2026-12-07 contra la documentación y una llamada real (`openspec/changes/weather-2-add-weather-forecast-endpoint/proposal.md`, sección "Verificación"). Esa verificación manual no es evidencia de run.

Errores: ver "Manejo de errores".

Properties del backend: ver "Configuración por entorno".

## Flujos principales

### get-current-weather-flow ✅
Disparador: consulta HTTP `GET /api/weather/current` (`src/main/mule/weather.xml:12-13`).
1. Registra inicio con `correlationId` y categoría `app.name` (`weather.xml:20-21`) 🔎.
2. Valida `city`: si está ausente, vacía o sólo tiene espacios, lanza `CITY_REQUIRED` (`weather.xml:23-27`) ✅.
3. Busca la ciudad en el dataset mock (sub-flow `find-current-weather-sub-flow`, `weather.xml:77-83`) ✅.
4. Si no la encuentra, lanza `CITY_NOT_FOUND` (`weather.xml:31-35`) ✅.
5. Registra fin (`weather.xml:37-38`) 🔎.
6. Responde 200 con el clima ✅.

Resultado: 200 con el JSON del clima, o un error según la tabla de "Manejo de errores".

### get-weather-forecast-flow 🔎
Disparador: consulta HTTP `GET /api/weather/forecast` (`src/main/mule/forecast.xml:12-13`).
1. Registra inicio con `correlationId` y categoría `app.name` (`forecast.xml`, logger de inicio) 🔎.
2. Valida `city` (`forecast.xml:24-27`) → `CITY_REQUIRED` 🔎.
3. Valida `days` si viene (`forecast.xml:29-33`) → `INVALID_DAYS`; si no viene, usa 3 (`forecast.xml:35-36`) 🔎.
4. Busca la ciudad en `mock/cities.json` (sub-flow `find-forecast-city-sub-flow`, `forecast.xml:110-117`) 🔎. Si no está, lanza `CITY_NOT_FOUND` (`forecast.xml:41-43`) 🔎.
5. Llama al backend (sub-flow `call-forecast-backend-sub-flow`, `forecast.xml:119-134`) y mapea la respuesta a `days[]` 🔎.
6. Registra fin y responde 200. Si algo falla, el handler de errores del flujo (`forecast.xml:51-107`) fija el status y el cuerpo según la tabla de errores 🔎.

### get-health-flow 🔎
Disparador: `GET /api/health`. Responde `{ status: "UP", app, version }` tomando `app.name` y `app.version` de las properties (`src/main/mule/health.xml:9-12`). No tiene logger ni manejo de errores propio (❓ en Preguntas abiertas: ERR-001 y CFG-001 preexistentes).

## Transformaciones clave
| Transformación | Regla | Fuente | Confianza |
|---|---|---|---|
| Normalización de `city` en `/current` | Se quitan espacios externos y se pasa a minúsculas antes de buscar | `src/main/resources/dwl/get-current-weather.dwl:3` | ✅ (test `get-current-weather-flow-city-normalized-test`) |
| Búsqueda en el mock de `/current` | Clave normalizada; si no existe, el resultado está vacío y el flujo responde 404 | `get-current-weather.dwl:4-6`, `weather.xml:31-35` | ✅ (tests `get-current-weather-flow-happy-path-test`, `get-current-weather-flow-city-unknown-test`) |
| Cuerpo de error | `{ code, message, correlationId, timestamp }`; `timestamp` en UTC con formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, sin fracciones de segundo | `src/main/resources/dwl/error-response.dwl:4-9` | ✅ (spec de `/current` + tests 400/404) |
| Cuerpo de error 500 | `message` fijo, sin detalle interno; `code` = `INTERNAL_ERROR` | `src/main/resources/dwl/internal-error-response.dwl:4-9` | ✅ `code` y ausencia de detalle (spec); 🔎 texto exacto del mensaje |
| Normalización de `city` en `/forecast` | Trim y minúsculas; clave en `mock/cities.json` | `src/main/resources/dwl/find-forecast-city.dwl` | 🔎 (tests de normalización y ciudad desconocida, sin evidencia vigente) |
| Respuesta del backend a `days[]` | Mapeo por índice sobre `daily.time`: `date`, `min` (`temperature_2m_min`), `max` (`temperature_2m_max`), `condition` | `src/main/resources/dwl/get-weather-forecast-response.dwl` | 🔎 |
| `weather_code` a `condition` | Tabla WMO; código no listado o ausente → `"Desconocido"` | `src/main/resources/dwl/wmo_condition.dwl` | 🔎 (traducción aprobada en gate 3, Q8) |
| Parámetros hacia el backend | `forecast_days` = `days`; `timezone` = zona de la ciudad | `src/main/resources/dwl/forecast-query-params.dwl` | 🔎 |
| Cuerpo de error 502/504 | `code` y `message` fijos, sin `error.description` ni datos del backend | `src/main/resources/dwl/backend-error-response.dwl` | 🔎 (textos de `message` [confirmar]) |

## Manejo de errores
Todas las respuestas de error usan el mismo cuerpo `{ code, message, correlationId, timestamp }`. Ningún error expone trazas, nombres de clases, host, URL ni detalle del backend ✅ para `/current` (spec) y 🔎 para `/forecast` (delta de la spec).

**`GET /api/weather/current`** ✅

| Situación | Comportamiento | Respuesta / efecto | Confianza |
|---|---|---|---|
| `city` ausente (`GET /api/weather/current` sin parámetros) | Se rechaza antes de buscar | 400, `code` = `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-missing-test`) |
| `city` vacía (`?city=`) | Se rechaza antes de buscar | 400, `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-empty-test`) |
| `city` con sólo espacios (`?city=%20%20`) | Se rechaza antes de buscar | 400, `CITY_REQUIRED` | ✅ (`get-current-weather-flow-city-blank-test`) |
| Ciudad fuera del dataset (p. ej. `Atlantis`) | No se encuentra en el mock | 404, `CITY_NOT_FOUND` | ✅ (`get-current-weather-flow-city-unknown-test`) |
| Forma `Almafuerte, Córdoba` | No se reconoce como ciudad | 404, `CITY_NOT_FOUND` | ✅ (`get-current-weather-flow-compound-city-not-found-test`) |
| Error no previsto durante la consulta | Se registra el error y se responde genérico | 500, `code` = `INTERNAL_ERROR`, `message` fijo | ✅ (`get-current-weather-flow-unexpected-error-test`; el test mockea el sub-flow de búsqueda, decisión REV-MUNIT-MOCK-001 del change WEATHER-1) |
| Sistema externo caído o timeout | No aplica: `/current` no llama a servicios externos | — | 🔎 (`get-current-weather-flow-no-external-calls-test`) |
| Método distinto de GET, rutas no definidas, barra final | Respuesta por defecto del listener, sin cuerpo de error propio | ❓ no especificado | ❓ |

**`GET /api/weather/forecast`** 🔎 (tests en `src/test/munit/forecast-test-suite.xml`, sin evidencia vigente)

| Situación | Comportamiento | Respuesta / efecto | Confianza |
|---|---|---|---|
| `city` ausente, vacía o sólo espacios | Se rechaza antes de llamar al backend | 400, `CITY_REQUIRED` | 🔎 (`get-weather-forecast-flow-city-missing-test`, `-city-empty-test`, `-city-blank-test`) |
| `days` inválido (vacío, no numérico, decimal, `0`, `8`, negativo) | Se rechaza antes de llamar al backend | 400, `INVALID_DAYS` | 🔎 (tests `days-zero`, `days-eight`, `days-not-numeric`, `days-decimal`, `days-empty`) |
| Ciudad fuera del dataset (p. ej. `Atlantis`, o `Almafuerte, Córdoba`) | No se encuentra en `mock/cities.json` | 404, `CITY_NOT_FOUND` | 🔎 (`get-weather-forecast-flow-city-not-found-test`, `-city-composite-not-found-test`) |
| Timeout del backend (5000 ms) | `HTTP:TIMEOUT` | 504, `BACKEND_TIMEOUT`, mensaje fijo | 🔎 (`get-weather-forecast-flow-backend-timeout-test`) |
| Backend inaccesible (`HTTP:CONNECTIVITY`) o 500, 502, 503, 504 del backend | Se traduce a error de backend no disponible | 502, `BACKEND_UNAVAILABLE`, mensaje fijo | 🔎 (tests `backend-connectivity`, `backend-500`, `backend-503`) |
| 4xx del backend (p. ej. 400 con `{ error, reason }`), 429 del backend (límite de cuota), 5xx sin tipo (501, 505) o error inesperado | Catch-all | 500, `INTERNAL_ERROR`, sin `reason` del backend | 🔎 (tests `backend-400`, `backend-429`, `unexpected-error`; los 5xx sin tipo no tienen test, riesgo aceptado en el gate 8) |

Decisiones de mapeo (gate 3, Q19): 429 y 5xx sin tipo dan 500, no 502. Un 500 con `INTERNAL_ERROR` puede deberse a que se agotó la cuota de Open-Meteo 🔎.

## Configuración por entorno
Única fuente de properties: `src/main/resources/properties/app-config.yaml` 🔎. No hay archivos por entorno (dev, uat, pro) ❓ ni secure properties 🔎. Ninguna property es sensible 🔎: el backend es una API pública sin credenciales.

| Property | Propósito | Sensible |
|---|---|---|
| `app.name` | Nombre de la aplicación; también es la categoría de los logs y del health | No 🔎 |
| `app.version` | Versión informada por `GET /api/health`; coincide con `pom.xml:6` | No ✅ (sincronía verificada con `version.mjs status`) |
| `http.port` | Puerto del listener HTTP (8081 en el repositorio) | No 🔎 |
| `forecast.backend.protocol` | Protocolo del backend (`HTTPS`) | No 🔎 |
| `forecast.backend.host` | Host del backend (`api.open-meteo.com`, público) | No 🔎 |
| `forecast.backend.port` | Puerto del backend (`443`) | No 🔎 |
| `forecast.backend.basePath` | Ruta base del backend (`/v1`) | No 🔎 |
| `forecast.backend.responseTimeout` | Timeout de respuesta del backend en ms (`5000`); al vencer, 504 `BACKEND_TIMEOUT` | No 🔎 |

- Valores por defecto en `app-config.yaml:7-12` y config del `http:request` en `src/main/mule/global.xml:16-23` que no tiene host ni puerto literales 🔎.
- Override por entorno: la spec exige que, con el host sobrescrito al arrancar (p. ej. con un parámetro `-D`), las llamadas vayan al host indicado ❓. No se verifica con MUnit; se verifica en UAT (gate 10). Es un riesgo aceptado en el gate 8.
- Por entorno: el valor de `http.port`, el host de despliegue y los hosts por entorno no están definidos en el repositorio ❓. Ver Preguntas abiertas.

## Dependencias relevantes
Versiones tomadas de `pom.xml` y `mule-artifact.json`. El baseline usado por la auditoría es el de ejemplo del perfil (`dependency-baseline.example.json`), no el corporativo; las comparaciones son orientativas ❓ (DEP-BASELINE-SRC-001).

| Componente | Versión | Dónde | Confianza |
|---|---|---|---|
| Mule runtime de la aplicación | 4.9.22 (`app.runtime`) | `pom.xml:12` | 🔎 ❓ alineación con el baseline (DEP-PRE-003) |
| Mule mínimo | 4.9.0 | `mule-artifact.json:2` (`minMuleVersion`) | 🔎 |
| Java | 17 | `mule-artifact.json:4` | 🔎 |
| mule-http-connector | 1.10.4 | `pom.xml:16` (dependencia en `pom.xml:55`) | 🔎 ❓ no validada contra el baseline (DEP-PRE-005). Sin CVSS ≥ 7 en OSV ✅ (evidencia vigente de `mulesoft-dependency-auditor`) |
| mule-maven-plugin | 4.10.3 | `pom.xml:13` | 🔎 ❓ fuera del baseline de ejemplo (DEP-PRE-001) |
| MUnit (runner, tools y plugin) | 3.7.5 | `pom.xml:14` | 🔎 ❓ fuera del baseline de ejemplo (DEP-PRE-002) |
| Runtime de pruebas MUnit | 4.9.24 | `pom.xml:15`, `pom.xml:39` (`runtimeVersion`) | 🔎 ❓ distinto del runtime de la aplicación (REV-RUNTIME-SPLIT-001) |

WEATHER-2 no agrega dependencias: el único cambio en `pom.xml` es la versión del artefacto (1.0.0 a 1.1.0, `pom.xml:6`) ✅ (evidencia vigente, DEP-WEATHER2-001). `mule-artifact.json` no cambia ✅. El conector HTTP ya era dependencia; la operación `http:request` no agrega ninguna nueva 🔎.

Sin conectores de bases de datos ni colas ✅ (`src/main/mule/` no contiene conectores de esos tipos). Llamadas salientes: sólo `/forecast`, hacia Open-Meteo 🔎.

## Cómo correr los tests
Requisitos:
- Java 17 y Maven con acceso al repositorio local (`~/.m2`). Las versiones de plugin y MUnit están en `pom.xml`.
- Runtime Mule **4.9.24** disponible localmente para MUnit (`pom.xml:15,39`). La edición (EE o CE) ❓ queda por confirmar.
- Se usa el modo offline (`-o`); el repositorio local debe tener las dependencias.

Comandos (idénticos en PowerShell y zsh/bash):
```
mvn -o test
mvn -o package -DskipTests
```

- `mvn -o test` ejecuta la suite MUnit (9 tests en `weather-test-suite.xml`, 1 en `health-test-suite.xml` y 28 en `forecast-test-suite.xml`) y el reporte de cobertura. El build falla si la cobertura de la aplicación baja de 80 % (`pom.xml:42-43`, `failBuild` activo) ✅ (configuración). El perfil del proyecto fija además 90 % para los flujos cambiados (`.mule-agents/project-profile.json:36`); el `pom.xml` no lo fuerza 🔎.
- Último resultado registrado: build de WEATHER-2 (`mulesoft-build`, 2026-12-07 04:07 UTC): **38 de 38 tests en verde**, 0 fallos, cobertura de la aplicación y de los flujos 100 %. ❓ Evidencia no vigente: su sello (`68b7e96cfafd5751`) no coincide con el estado actual (`4a6104525e6b14d6`). El bump de versión de `pom.xml` y `app-config.yaml` (04:19 UTC) es posterior a esa corrida; el código de los flujos es anterior. Re-ejecutar `mvn -o test` y sellar antes del gate 9.
- El test `get-current-weather-flow-no-external-calls-test` y los 9 tests de `/current` siguen en `weather-test-suite.xml` sin cambios ✅ (spec y test presentes).

Cómo correr la aplicación ❓: el repositorio no documenta cómo levantarla en un entorno compartido. Lo que sí está verificado es que el build genera el artefacto (`mvn -o package -DskipTests`) ✅ en la última corrida registrada (build-log de WEATHER-2). Desplegar y probar en un runtime 4.9.x no está verificado: ver Preguntas abiertas.

## Limitaciones
| Limitación | Efecto para consumidores y soporte | Confianza |
|---|---|---|
| Open-Meteo free API: sólo uso no comercial | Si el uso del servicio pasa a ser comercial, se requiere el plan de clientes de Open-Meteo (`customer-api.open-meteo.com` + `apikey`), fuera de alcance de WEATHER-2 | ✅ decisión Q13 (gate 3); 🔎 fuente pública (https://open-meteo.com/en/terms) |
| Cuotas de la free API: 10.000 llamadas/día, 5.000/hora, 600/min | Al agotarse, el backend responde 429 y el servicio devuelve 500 `INTERNAL_ERROR` | 🔎 |
| Sin SLA ni garantía de disponibilidad del backend | Pueden aparecer 502 `BACKEND_UNAVAILABLE` y 504 `BACKEND_TIMEOUT` sin aviso | 🔎 |
| Sin reintentos ni caché (Q12, D4) | Cada consulta hace una llamada al backend; una falla transitoria se devuelve como error | 🔎 |
| Datos sólo de Almafuerte, Córdoba | Otras ciudades responden 404 `CITY_NOT_FOUND`; agregar ciudades requiere coordenadas en `mock/cities.json` | ✅ (spec delta y dataset) |
| Pronóstico limitado a 7 días | `days` mayor que 7 da 400 `INVALID_DAYS`, aunque el backend admita hasta 16 | 🔎 |
| Temperaturas sin redondeo propio | `min` y `max` salen tal como los devuelve el backend | ❓ (Q7) |
| 5xx sin tipo (501, 505) dan 500 sin test | Comportamiento por revisión del catch-all; riesgo aceptado en el gate 8 | 🔎 |
| Override de properties por entorno no verificado | Riesgo aceptado en el gate 8; se valida en UAT | ❓ |
| Conectividad HTTPS saliente en los entornos | Sin confirmar; si no hay salida a `api.open-meteo.com:443`, `/forecast` responde 502 | ❓ (Q21) |
| Trazas y datos del backend | Ningún error de `/forecast` incluye host, URL ni `reason` del backend | 🔎 (spec delta y tests) |

## Atribución
Weather data by [Open-Meteo.com](https://open-meteo.com/). Licencia CC-BY 4.0 ✅ (decisión Q13 del gate 3, que pide esta atribución en el README).

## Historial de cambios
| Versión | Change (OpenSpec) | Resumen |
|---|---|---|
| 1.1.0 | `weather-2-add-weather-forecast-endpoint` (WEATHER-2) | Agrega `GET /api/weather/forecast` con pronóstico diario de Open-Meteo, dataset de ciudades, properties `forecast.backend.*`, errores 400/404/500/502/504 y atribución CC-BY 4.0. 28 tests MUnit con backend mockeado. Gates 3 y 8 aprobados el 2026-12-07 (código congelado). Pendiente: release (gate 9, con Q21), UAT (gate 10, con override por entorno) y archive. |
| 1.0.0 | `weather-1-add-current-weather-endpoint` (WEATHER-1) | Agrega `GET /api/weather/current` con datos mock, errores 400/404/500 y documentación funcional. Aprobado en el gate 8 el 2026-12-05. Release `v1.0.0` (tag `v1.0.0`); change archivado en `openspec/changes/archive/2026-12-05-weather-1-add-current-weather-endpoint`. |

`GET /api/health` existía antes de WEATHER-1 (commit `ad60434`) y no tiene fila propia en el historial.

## Preguntas abiertas
Por confirmar. Los identificadores que se mencionan (ERR-001, CFG-001, REV-…) son marcas de los reportes de evidencia del run; ningún ticket de seguimiento está creado todavía.

### Bloqueantes para el gate 9 (release 1.1.0)
- **Q21, conectividad HTTPS saliente**: confirmar que los entornos de despliegue pueden salir a `api.open-meteo.com:443` (truststore, proxy, firewall). Sin esto, `/forecast` responde 502 en el entorno. ❓
- **Evidencia no vigente**: re-ejecutar `mvn -o test` y sellar la evidencia de build y MUnit con el estado actual (sello `4a6104525e6b14d6`). La corrida registrada tiene el sello `68b7e96cfafd5751`. ❓

### Para UAT (gate 10)
- **Override de properties del backend por entorno**: verificar que `forecast.backend.host` (y los demás `forecast.backend.*`) se pueden sobrescribir al arrancar y que las llamadas cambian de host. ❓
- **Smoke de despliegue en runtime 4.9.x** (excepción `REV7-003` del change WEATHER-1): los `exportedResources` `dw/test/*`, `MunitTools.dwl` y la stdlib de DataWeave aparecen declarados en `mule-artifact.json` del jar, pero no están físicamente en el jar `target/weather-api-1.0.0-SNAPSHOT-mule-application.jar`. Pendiente: correr el smoke y un ticket [confirmar] para excluirlos. ❓
- **Runtime de pruebas**: alinear o documentar la diferencia entre el runtime de la app (4.9.22) y el de MUnit (4.9.24), y confirmar si corresponde EE o CE. ❓

### Consumidores y uso
- ¿Qué consumidores usan `/forecast` y `/current`? ❓
- ¿Qué pasa con un query param repetido (`?city=a&city=b`)? No está en la spec; hoy el flujo toma un solo valor 🔎.
- Si el uso de Open-Meteo pasa a ser comercial, ¿se contrata el plan de clientes? ❓ (Q13)

### Comportamiento no especificado
- ¿Qué respuesta debe dar el servicio ante métodos distintos de GET, rutas no definidas o barra final? Hoy responde el listener por defecto ❓.
- ¿Cuándo se agregan más ciudades al mock y de dónde salen sus coordenadas? Hoy sólo Almafuerte, Córdoba ❓.
- ¿Hace falta un test que verifique el texto exacto del mensaje 500 y de los mensajes 502/504? Hoy sólo se verifica que no esté vacío ❓ (opcional, no bloquea).

### Tickets y tooling
- **ERR-001 y CFG-001** (preexistentes en `health.xml` y `global.xml`, fuera del alcance de WEATHER-1 y WEATHER-2): ticket aparte [confirmar] ❓.
- **Alineación baseline/toolchain**: DEP-PRE-001/002/003 (mule-maven-plugin 4.10.3, MUnit 3.7.5 y runtime de test 4.9.24 frente a la app 4.9.22) y la ruta del baseline corporativo (DEP-BASELINE-SRC-001). Ticket de alineación [confirmar] ❓.
- **Tags**: `version.mjs status` lista como último tag `v1.0.0`, y el historial de WEATHER-1 mencionaba `v1.0.0-rc.1`. Confirmar si ese release candidate existe como tag ❓.
- **REV-TEST-HOST-001**: el host `localhost` está escrito literal en las suites de test. Ticket [confirmar] ❓.
- **Sello de evidencias (REV7-006)**: `evidence-contract` no sella los archivos sin trackear (`src/main/resources/dwl/`, `src/main/resources/mock/`, el change de OpenSpec). Ticket de tooling [confirmar] ❓.
- **Cómo levantar la aplicación en un entorno compartido** y host de despliegue: no documentados en el repositorio ❓.

<!-- manual -->
<!-- Secciones agregadas a mano: el agente no las modifica -->
<!-- /manual -->
