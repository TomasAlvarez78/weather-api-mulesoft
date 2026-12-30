# weather-api

> Versión: **1.2.1** (WEATHER-7, carril fix), indicada en `pom.xml:6` y `src/main/resources/properties/app-config.yaml:3`. Versión anterior: **1.2.0** (WEATHER-5) · Última actualización: 2026-12-30 · Generado por `mulesoft-functional-doc` (revisar marcas de confianza)
> Leyenda: ✅ Verificado · 🔎 Inferido · ❓ Por confirmar
> Estado del change `weather-3-fix-forecast-missing-daily` (ticket WEATHER-3, carril fix): gates 3, 8 y 10 aprobados el 2026-12-29; change archivado en `openspec/changes/archive/2026-12-29-weather-3-fix-forecast-missing-daily/`. La spec `weather-forecast` en `openspec/specs/` ya incluye sus requisitos (5 agregados y 1 modificado). Publicado el 2026-12-29: merge del PR #3 en develop (`5bf3834`) y tag final `v1.1.1`.
> Estado del change `weather-5-add-health-time-endpoint` (ticket WEATHER-5, carril feature): gates 3, 8 y 10 aprobados el 2026-12-30; change archivado en `openspec/changes/archive/2026-12-30-weather-5-add-health-time-endpoint/`; spec consolidada en `openspec/specs/health-time/spec.md`. Versión 1.2.0 en `pom.xml:6` y `app-config.yaml:3`. Publicado el 2026-12-30: merge del PR #5 en develop (`5c04118`) y tag final `v1.2.0`.
> Estado del change `weather-7-add-global-error-handler` (ticket WEATHER-7, carril fix): gates 3, 8 y 10 aprobados el 2026-12-30; change archivado en `openspec/changes/archive/2026-12-30-weather-7-add-global-error-handler/`; specs consolidadas en `openspec/specs/health/spec.md` (nueva, sólo el requisito de error) y `openspec/specs/health-time/spec.md`. Agrega el handler global de errores y el 500 en JSON de los dos endpoints de health (ERR-001).
> Estado previo: change `weather-2-add-weather-forecast-endpoint` (WEATHER-2, carril feature) archivado el 2026-12-07; gates 3, 8 y 10 aprobados ese día. Release anterior: 1.0.0 (WEATHER-1, tag `v1.0.0`).

Integración Mule 4.9 / Java 17 que expone una API HTTP con cuatro recursos:

- `GET /api/health`: estado de la aplicación; ante un error no previsto, responde 500 con el cuerpo de error de la API (WEATHER-7). ✅
- `GET /api/health/time`: estado y hora actual de la JVM, en su zona horaria. ✅ Ante un error no previsto, responde 500 con el mismo cuerpo (WEATHER-7). ✅
- `GET /api/weather/current?city=<ciudad>`: clima actual de una ciudad, con **datos mock** incluidos en la aplicación. ✅
- `GET /api/weather/forecast?city=<ciudad>[&days=1..7]`: pronóstico diario de una ciudad, con datos de Open-Meteo. ✅

## Propósito ✅ / 🔎
Permite a los consumidores de la API consultar el clima de una ciudad:

- ✅ `/current` devuelve el clima actual con datos de prueba (mock) incluidos en la aplicación; no depende de servicios externos. Fuente: `openspec/specs/current-weather/spec.md`.
- ✅ `/forecast` devuelve el pronóstico diario (de 1 a 7 días, 3 por defecto) consultando la API pública de Open-Meteo. Fuente: `openspec/specs/weather-forecast/spec.md` (consolidada al archivar WEATHER-2 y WEATHER-3), con 40 tests MUnit en `src/test/munit/forecast-test-suite.xml` (12 de ellos agregados en WEATHER-3, para respuestas del backend sin datos y datos incompletos; ver Cómo correr los tests).

En ambos casos sólo existe la ciudad Almafuerte, Córdoba, y la temperatura se expresa en grados Celsius.

El health check (`GET /api/health`) ya existía antes de WEATHER-1. Su propósito lo marca 🔎 porque no tiene spec propia en OpenSpec, sólo un test (`get-health-returns-up`, `src/test/munit/health-test-suite.xml`).

## Sistemas involucrados ✅ / 🔎 / ❓
| Sistema | Rol (origen/destino) | Protocolo / conector | Notas |
|---|---|---|---|
| Cliente HTTP consumidor | Origen de las consultas | HTTP (listener `httpListenerConfig`, `src/main/mule/global.xml:13`) ✅ | Ningún consumidor conocido todavía: ❓ ver Preguntas abiertas |
| Dataset de clima mock | Origen de los datos de `/current` | Classpath (`mock/current-weather.json`) ✅ | No es un sistema externo; viaja dentro del artefacto |
| Dataset de ciudades | Origen de coordenadas y zona horaria de `/forecast` | Classpath (`src/main/resources/mock/cities.json`) ✅ | Sólo Almafuerte: latitud -32.19227, longitud -64.25569, zona `America/Argentina/Cordoba` (spec `weather-forecast`, requisito de consulta; test `get-weather-forecast-flow-backend-query-params-test`). Fuente de las coordenadas: Geocoding API de Open-Meteo, id 3866237 (`openspec/changes/archive/2026-12-07-weather-2-add-weather-forecast-endpoint/proposal.md`, Q5) |
| Open-Meteo Forecast API (`api.open-meteo.com`, ruta `/v1/forecast`) | Destino de `/forecast` | HTTPS, `http:request` con `openMeteoRequestConfig` (`src/main/mule/global.xml:18`; llamada en `src/main/mule/forecast.xml:126`) ✅ contrato de la llamada (spec); tests con backend mockeado | API gratuita sin API key: sólo uso no comercial, sin SLA. Ver Limitaciones y Atribución. |
| Servicios externos para `/current` | Ninguno | — ✅ | Requisito "Sin dependencias de sistemas externos" (`openspec/specs/current-weather/spec.md`); test `get-current-weather-flow-no-external-calls-test` |
| Conectividad HTTPS saliente desde los entornos | Permite llegar a `api.open-meteo.com:443` | — ❓ | Q21 confirmada para el alcance local (ver Preguntas abiertas); entornos de despliegue [confirmar] |

## Interfaz expuesta ✅ / 🔎 / ❓
| Método | Recurso | Descripción | Respuestas |
|---|---|---|---|
| GET | `/api/weather/current?city=<ciudad>` | Clima actual de la ciudad indicada ✅ | 200 clima · 400 `CITY_REQUIRED` · 404 `CITY_NOT_FOUND` · 500 `INTERNAL_ERROR` ✅ |
| GET | `/api/weather/forecast?city=<ciudad>&days=<1..7>` | Pronóstico diario de la ciudad (`days` por defecto 3) ✅ | 200 pronóstico · 400 `CITY_REQUIRED` / `INVALID_DAYS` · 404 `CITY_NOT_FOUND` · 500 `INTERNAL_ERROR` (también si el backend responde 200 sin datos de pronóstico utilizables) · 502 `BACKEND_UNAVAILABLE` · 504 `BACKEND_TIMEOUT` ✅ |
| GET | `/api/health` | Estado, nombre y versión de la aplicación 🔎 (`src/main/mule/health.xml:10-17`) | 200 `{ "status": "UP", "app": "...", "version": "..." }` 🔎 · 500 `INTERNAL_ERROR` en JSON ante error no previsto ✅ (WEATHER-7) |
| GET | `/api/health/time` | Estado y hora actual de la JVM, en su zona horaria ✅ (`src/main/mule/health.xml:21-29`) | 200 `{ "status": "UP", "time": "..." }` ✅ · 500 `INTERNAL_ERROR` en JSON ante error no previsto ✅ (WEATHER-7) |
| Otros métodos y rutas no definidas | — | Respuesta por defecto del listener (p. ej. 405 o 404 sin cuerpo JSON) 🔎 | ❓ La spec no lo cubre; ver Preguntas abiertas |

Puerto del listener: `${http.port}` (8081 en `src/main/resources/properties/app-config.yaml:5`) 🔎. El listener escucha en `0.0.0.0` (`src/main/mule/global.xml:14`); ese host literal es un hallazgo preexistente (CFG-001) sin ticket propio todavía ❓.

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

### GET /api/weather/forecast ✅

Weather data by [Open-Meteo.com](https://open-meteo.com/) (licencia CC-BY 4.0).

**Request**: `GET /api/weather/forecast?city=<ciudad>&days=<1..7>` ✅ (spec `openspec/specs/weather-forecast/spec.md`, requisitos de ciudad y de días).
- `city`: obligatorio. Mismas reglas que `/current`: no distingue mayúsculas, ignora espacios externos y `Almafuerte, Córdoba` no se reconoce (404). Ausente, vacía o sólo espacios → 400 `CITY_REQUIRED` ✅.
- `days`: opcional, entero de 1 a 7; si no se envía, son 3 días ✅. Vacío, sólo espacios, no numérico, decimal, `0` o `8` → 400 `INVALID_DAYS` ✅. El backend admite hasta 16 días; este servicio limita a 7 (decisión Q2 del gate 3) ✅.
- Orden de validación: `city` → `days` → ciudad desconocida (Q3) ✅ (tests `get-weather-forecast-flow-city-missing-days-invalid-test`, `get-weather-forecast-flow-city-not-found-days-invalid-test`). Ninguno de estos errores llama al backend ✅.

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

- `days` sale en el orden de fechas del backend ✅ (spec, escenario de 3 días; test `get-weather-forecast-flow-happy-path-3-days-test`). `date` es la fecha que devuelve el backend, en la zona de la ciudad (`America/Argentina/Cordoba`, Q6) ✅.
- `min` y `max` son las temperaturas diarias tal como las devuelve el backend, sin redondeo propio ✅ (spec). Detalle de redondeo: ❓ (Q7).
- Datos incompletos ✅ (WEATHER-3, decisión P3): si el backend informa al menos una fecha con alguna temperatura, la respuesta es 200 con los días informados, aunque sean menos que los pedidos (`days=7` con 3 fechas da 3 elementos, en el orden de `daily.time`; test `get-weather-forecast-flow-backend-fewer-days-test`). Si falta alguna temperatura, ese valor sale como `null`: `min` null cuando faltan mínimas (`...-backend-one-min-null-test`), `max` null cuando el array de máximas es más corto (`...-backend-short-max-array-test`), y `min` null cuando sólo llegan máximas (`...-backend-only-max-test`). Si ningún día trae temperaturas, o no hay fechas, la respuesta es error 500 (ver "Manejo de errores").
- Las temperaturas no numéricas se devuelven tal cual, sin validar (P7). Riesgo aceptado, ver Limitaciones.
- `condition` sale de la tabla de códigos WMO de `src/main/resources/dwl/wmo_condition.dwl`, con la traducción al español aprobada en el gate 3 (Q8) ✅ (spec, requisito de WMO; tests `get-weather-forecast-flow-condition-clear-test`, `-condition-storm-test`, `-condition-unknown-test`). Un código no listado o ausente da `"Desconocido"` ✅.

**Llamada al backend** ✅: una sola `GET /v1/forecast` por consulta, con `latitude`, `longitude`, `daily=temperature_2m_max,temperature_2m_min,weather_code`, `forecast_days` (igual a `days`) y `timezone` (zona de la ciudad) (spec, escenario "Parámetros enviados al backend"; test `get-weather-forecast-flow-backend-query-params-test`). Sin reintentos (Q12) 🔎. La forma de la respuesta y el error 400 del backend se verificaron a mano el 2026-12-07 contra la documentación y una llamada real (`openspec/changes/archive/2026-12-07-weather-2-add-weather-forecast-endpoint/proposal.md`, sección "Verificación"). Esa verificación manual no es evidencia de run.

Errores: ver "Manejo de errores".

Properties del backend: ver "Configuración por entorno".

### GET /api/health/time ✅

**Request**: `GET /api/health/time`, sin parámetros ✅ (spec `openspec/specs/health-time/spec.md`, requisito "Informar la señal de vida con la hora de la JVM"). `/api/health` no cambió.

**200 OK** (ejemplo ilustrativo, con la JVM en UTC-3):

```json
{
  "status": "UP",
  "time": "2026-12-30T15:04:05.123-03:00"
}
```

- `status` es siempre `"UP"` ✅.
- `time` es la hora actual de la JVM, calculada en cada llamada ✅ (`health.xml:28`). Formato ISO-8601 `yyyy-MM-ddTHH:mm:ss.SSS±HH:mm`: siempre 3 decimales en los segundos y desfase numérico ✅ (spec; assert de formato en `src/test/munit/health-test-suite.xml:48`).
- Zona: la de la JVM, no la del cliente ✅ (spec, requisito "Expresar la hora en la zona horaria de la JVM"; `health.xml:28` usa `now()` sin conversión; assert del desfase en `health-test-suite.xml:53`).
- Con la JVM en UTC el desfase se escribe `+00:00`, por ejemplo `2026-12-30T18:04:05.123+00:00`, y nunca `Z` ✅ (spec; assert de formato que rechaza `Z`). Esta comprobación en UTC se hizo en una corrida puntual con `TZ=UTC` (tarea 2.3, `.mule-agents/runs/weather-5-add-health-time-endpoint/munit-log-05.txt`); no se repite en cada build.
- La hora es la del reloj del servidor: `time` no se compara con la hora del cliente ✅ (ver Limitaciones).

Errores: ante un error no previsto, 500 con el cuerpo de error de la API (WEATHER-7; ver "Manejo de errores"). Otros métodos y rutas siguen la respuesta por defecto del listener (ver Interfaz expuesta).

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

### get-weather-forecast-flow ✅
Disparador: consulta HTTP `GET /api/weather/forecast` (`src/main/mule/forecast.xml:12-13`).
1. Registra inicio con `correlationId` y categoría `app.name` (`forecast.xml`, logger de inicio) 🔎.
2. Valida `city` (`forecast.xml:24-27`) → `CITY_REQUIRED` ✅ (tests `get-weather-forecast-flow-city-*`).
3. Valida `days` si viene (`forecast.xml:29-33`) → `INVALID_DAYS`; si no viene, usa 3 (`forecast.xml:35-36`) ✅ (tests `days-*`).
4. Busca la ciudad en `mock/cities.json` (sub-flow `find-forecast-city-sub-flow`, `forecast.xml:110-117`) ✅. Si no está, lanza `CITY_NOT_FOUND` (`forecast.xml:41-43`) ✅.
5. Llama al backend (sub-flow `call-forecast-backend-sub-flow`, `forecast.xml:119-145`) ✅ (tests `happy-path-3-days`, `backend-*`).
6. Valida la respuesta del backend ✅ (WEATHER-3). El transform "Verificar datos de pronóstico" (`forecast.xml:129-134`) evalúa `src/main/resources/dwl/has-forecast-data.dwl` y guarda el resultado en `vars.hasForecastData` sin cambiar el payload. Si el resultado es `false` (no hay fechas, o ninguna fecha trae mínima ni máxima), el `choice` de `forecast.xml:135-139` lanza `APP:INVALID_BACKEND_RESPONSE`, que responde 500 `INTERNAL_ERROR` por el catch-all (`forecast.xml:96-106`). Un 200 que no es JSON falla al evaluar ese archivo con `MULE:EXPRESSION` y también responde 500.
7. Mapea la respuesta a `days[]` ✅ (`src/main/resources/dwl/get-weather-forecast-response.dwl`, `forecast.xml:140-144`; tests `happy-path-3-days`, `backend-*`).
8. Responde 200 ✅. El registro de fin 🔎. Si algo falla, el handler de errores del flujo (`forecast.xml:51-107`) fija el status y el cuerpo según la tabla de errores ✅ (tests de errores de backend e `unexpected-error`).

### get-health-flow 🔎
Disparador: `GET /api/health` (`src/main/mule/health.xml:10-17`). Responde `{ status: "UP", app, version }` tomando `app.name` y `app.version` de las properties (`health.xml:17`) 🔎. Ante un error no previsto, el listener responde 500 con el cuerpo de error de la API (`health.xml:11-16`) ✅ y el handler global registra el error (`global.xml:30-42`) 🔎; ningún test asserta el log. No tiene loggers de inicio ni de fin (criterio del change, fuera de alcance).

### get-health-time-flow ✅
Disparador: `GET /api/health/time` (`src/main/mule/health.xml:21-29`, listener en `httpListenerConfig`).
1. Recibe la consulta HTTP (`health.xml:22`) ✅.
2. Responde 200 con `status` `"UP"` y `time` = `now()` formateado como `yyyy-MM-ddTHH:mm:ss.SSSxxx` (`health.xml:28`) ✅. Se evalúa en cada llamada.

Resultado: 200 JSON `{ status, time }`. Ante un error no previsto, 500 con el cuerpo de error de la API (WEATHER-7) ✅; el handler global registra el error. No tiene loggers propios, criterio aceptado en el gate 3 (P2) ✅. Tests: `get-health-time-flow-happy-path-test` (`src/test/munit/health-test-suite.xml:30-55`) ✅ y `get-health-time-flow-unexpected-error-test` (`src/test/munit/health-test-suite.xml:88-117`) ✅ (ver Cómo correr los tests).

## Transformaciones clave
| Transformación | Regla | Fuente | Confianza |
|---|---|---|---|
| Normalización de `city` en `/current` | Se quitan espacios externos y se pasa a minúsculas antes de buscar | `src/main/resources/dwl/get-current-weather.dwl:3` | ✅ (test `get-current-weather-flow-city-normalized-test`) |
| Búsqueda en el mock de `/current` | Clave normalizada; si no existe, el resultado está vacío y el flujo responde 404 | `get-current-weather.dwl:4-6`, `weather.xml:31-35` | ✅ (tests `get-current-weather-flow-happy-path-test`, `get-current-weather-flow-city-unknown-test`) |
| Normalización de `city` en `/forecast` | Trim y minúsculas; clave en `mock/cities.json` | `src/main/resources/dwl/find-forecast-city.dwl` | ✅ (spec, requisito de ciudad sin distinguir mayúsculas; test `get-weather-forecast-flow-city-normalized-test`) |
| Cuerpo de error | `{ code, message, correlationId, timestamp }`; `timestamp` en UTC con formato `yyyy-MM-dd'T'HH:mm:ss'Z'`, sin fracciones de segundo | `src/main/resources/dwl/error-response.dwl:4-9` | ✅ (spec de `/current` + tests 400/404) |
| Cuerpo de error 500 | `message` fijo, sin detalle interno; `code` = `INTERNAL_ERROR` | `src/main/resources/dwl/internal-error-response.dwl:4-9` | ✅ `code`, `message` fijo y ausencia de detalle (spec; tests `unexpected-error`, `backend-400`, `backend-429`, `backend-daily-missing`) |
| Respuesta del backend a `days[]` | Mapeo por índice sobre `daily.time`: `date`, `min` (`temperature_2m_min`), `max` (`temperature_2m_max`), `condition`. Si un array es más corto o trae null en esa posición, `min`/`max` salen null | `src/main/resources/dwl/get-weather-forecast-response.dwl` | ✅ (spec, escenario de 3 días; test `get-weather-forecast-flow-happy-path-3-days-test`; faltantes en `backend-one-min-null`, `backend-short-max-array`, `backend-only-max`, WEATHER-3) |
| Validación de la respuesta del backend (WEATHER-3) | Boolean `true` si al menos una fecha de `daily.time` tiene `temperature_2m_min` o `temperature_2m_max` no null (0 °C es válido). `false` lanza `APP:INVALID_BACKEND_RESPONSE`. No modifica el payload que recibe el mapeo | `src/main/resources/dwl/has-forecast-data.dwl`; uso en `src/main/mule/forecast.xml:132` y `:135-139` | ✅ (spec de WEATHER-3; tests `backend-daily-missing`, `-daily-null`, `-time-missing`, `-time-null`, `-time-empty`, `-temperatures-missing`, `-temperatures-all-null`, `-not-json`) |
| `weather_code` a `condition` | Tabla WMO; código no listado o ausente → `"Desconocido"` | `src/main/resources/dwl/wmo_condition.dwl` | ✅ (spec, requisito WMO; tests `condition-clear`, `condition-storm`, `condition-unknown`). Traducción aprobada en gate 3, Q8 |
| Formato de `time` en `/health/time` | `now()` con `yyyy-MM-ddTHH:mm:ss.SSSxxx`: 3 decimales y desfase `±HH:mm`, `+00:00` en UTC y nunca `Z` | `src/main/mule/health.xml:28` | ✅ (spec de WEATHER-5; test `get-health-time-flow-happy-path-test`, assert de formato en `health-test-suite.xml:48`; UTC en corrida puntual con `TZ=UTC`) |
| Parámetros hacia el backend | `forecast_days` = `days`; `timezone` = zona de la ciudad | `src/main/resources/dwl/forecast-query-params.dwl` | ✅ (spec, escenario "Parámetros enviados al backend"; test `get-weather-forecast-flow-backend-query-params-test`) |
| Cuerpo de error 502/504 | `code` y `message` fijos, sin `error.description` ni datos del backend | `src/main/resources/dwl/backend-error-response.dwl` | ✅ códigos, `message` fijo y ausencia de datos del backend (spec; tests `backend-timeout` con "Weather provider timed out", `backend-connectivity`, `backend-500` y `backend-503` con "Weather provider unavailable") |

## Manejo de errores
Todas las respuestas de error usan el mismo cuerpo `{ code, message, correlationId, timestamp }`. Ningún error expone trazas, nombres de clases, host, URL ni detalle del backend ✅ para `/current` (spec) y para `/forecast` (spec consolidada y tests de errores). Desde WEATHER-7, el 500 de los dos endpoints de health usa el mismo cuerpo ✅ (requisitos en `openspec/specs/health/spec.md` y `openspec/specs/health-time/spec.md`; tests en `health-test-suite.xml`).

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

**`GET /api/health` y `GET /api/health/time`** ✅ (WEATHER-7; requisitos en `openspec/specs/health/spec.md` y `openspec/specs/health-time/spec.md`, change archivado en `openspec/changes/archive/2026-12-30-weather-7-add-global-error-handler/`)

| Situación | Comportamiento | Respuesta / efecto | Confianza |
|---|---|---|---|
| Error no previsto al procesar la consulta | El flujo termina en error; el handler global registra el error con `path` y `correlationId` (`src/main/mule/global.xml:30-42`) y el listener responde | 500, `application/json`, `{ code: "INTERNAL_ERROR", message: "Unexpected error processing the request", correlationId, timestamp }`, sin detalle interno (`src/main/resources/dwl/internal-error-response.dwl`) | ✅ Tests `get-health-flow-unexpected-error-test` (`src/test/munit/health-test-suite.xml:57-86`) y `get-health-time-flow-unexpected-error-test` (`:88-117`), que llaman por HTTP al listener real. El fallo se simula con mock de `set-payload` (excepción P1 del gate 3 de WEATHER-7). 🔎 El log con `path` y `correlationId` no lo asserta ningún test; se comprobó en el log del build |
| Error no previsto con un listener sin `http:error-response` | El cliente recibe la respuesta por defecto del listener, no el cuerpo de la API | Puede mostrar el mensaje, el script y la traza del error | 🔎 Ver la advertencia debajo |

> **Advertencia para mantenimiento** 🔎: el handler global (`defaultErrorHandler-ref`, `src/main/mule/global.xml:27`) se hereda por los flujos sin handler propio, pero **cada listener HTTP nuevo necesita su propio `http:error-response`**. Con sólo el handler global, el chequeo de ERR-001 quedaría en verde, pero el cliente seguiría sin recibir el JSON de error (tabla de pruebas de `openspec/changes/archive/2026-12-30-weather-7-add-global-error-handler/diagnosis.md`). El detalle expuesto se comprobó en un flujo de prueba; en los flujos de health es inferido.

**`GET /api/weather/forecast`** ✅ (spec `openspec/specs/weather-forecast/spec.md` + 40 tests MUnit en `src/test/munit/forecast-test-suite.xml`; run vigente de WEATHER-3, ver Cómo correr los tests)

| Situación | Comportamiento | Respuesta / efecto | Confianza |
|---|---|---|---|
| `city` ausente, vacía o sólo espacios | Se rechaza antes de llamar al backend | 400, `CITY_REQUIRED` | ✅ (`get-weather-forecast-flow-city-missing-test`, `-city-empty-test`, `-city-blank-test`) |
| `days` inválido (vacío, no numérico, decimal, `0`, `8`, negativo) | Se rechaza antes de llamar al backend | 400, `INVALID_DAYS` | ✅ (tests `days-zero`, `days-eight`, `days-not-numeric`, `days-decimal`, `days-empty`; negativo cubierto por la spec, sin test propio) |
| Ciudad fuera del dataset (p. ej. `Atlantis`, o `Almafuerte, Córdoba`) | No se encuentra en `mock/cities.json` | 404, `CITY_NOT_FOUND` | ✅ (`get-weather-forecast-flow-city-not-found-test`, `-city-composite-not-found-test`) |
| Timeout del backend (5000 ms) | `HTTP:TIMEOUT` | 504, `BACKEND_TIMEOUT`, mensaje fijo | ✅ (`get-weather-forecast-flow-backend-timeout-test`) |
| Backend inaccesible (`HTTP:CONNECTIVITY`) o 500, 502, 503, 504 del backend | Se traduce a error de backend no disponible | 502, `BACKEND_UNAVAILABLE`, mensaje fijo | ✅ (tests `backend-connectivity`, `backend-500`, `backend-503`; el 502 y el 504 del backend no tienen test propio, cubiertos por el mismo mapeo) |
| 4xx del backend (p. ej. 400 con `{ error, reason }`), 429 del backend (límite de cuota), 5xx sin tipo (501, 505) o error inesperado | Catch-all | 500, `INTERNAL_ERROR`, sin `reason` del backend | ✅ (tests `backend-400`, `backend-429`, `unexpected-error`); 🔎 los 5xx sin tipo (501, 505) no tienen test, riesgo aceptado en el gate 8 |
| Backend responde 200 sin `daily` o con `daily` null | Se valida la respuesta antes de mapearla (`has-forecast-data.dwl`) y se lanza `APP:INVALID_BACKEND_RESPONSE`, tipo interno que no ve el consumidor | 500, `INTERNAL_ERROR`, `message` fijo, sin `days` | ✅ (`get-weather-forecast-flow-backend-daily-missing-test`, `-backend-daily-null-test`) |
| Backend responde 200 con `daily` sin fechas (`time` ausente, null o vacío) | `APP:INVALID_BACKEND_RESPONSE` | 500, `INTERNAL_ERROR`, sin `days` | ✅ (`-backend-time-missing-test`, `-backend-time-null-test`, `-backend-time-empty-test`) |
| Backend responde 200 con fechas, pero ninguna con mínima ni máxima | `APP:INVALID_BACKEND_RESPONSE` | 500, `INTERNAL_ERROR`, sin `days` | ✅ (`-backend-temperatures-missing-test`, `-backend-temperatures-all-null-test`) |
| Backend responde 200 con un cuerpo que no es JSON | Falla al evaluar `has-forecast-data.dwl` con error interno `MULE:EXPRESSION` (no `APP:INVALID_BACKEND_RESPONSE`); el catch-all responde igual | 500, `INTERNAL_ERROR`, sin `days` | ✅ (`get-weather-forecast-flow-backend-not-json-test`, que comprueba 500, `INTERNAL_ERROR` y ausencia de `days`; el tipo `MULE:EXPRESSION` se ve en el log de MUnit, no en un assert); el Content-Type del 200 sin test (ver Limitaciones) |
| Backend responde 200 con menos días que los pedidos, o con temperaturas faltantes | Se devuelven los días que informa el backend; los valores faltantes salen en `null` | 200 con los días informados | ✅ (`-backend-fewer-days-test`, `-backend-one-min-null-test`, `-backend-short-max-array-test`, `-backend-only-max-test`) |

Las filas agregadas por WEATHER-3 (respuestas sin datos, 200 que no es JSON y datos incompletos) tienen su requisito en `openspec/specs/weather-forecast/spec.md` y tests en verde en el run vigente.

Decisiones de mapeo (gate 3, Q19): 429 y 5xx sin tipo dan 500, no 502 ✅ (spec). Un 500 con `INTERNAL_ERROR` puede deberse a que se agotó la cuota de Open-Meteo 🔎, y desde WEATHER-3 también a una respuesta del backend sin pronóstico utilizable ✅ (sin `daily`, sin fechas o sin temperaturas).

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

- Valores por defecto en `app-config.yaml:7-12` y config del `http:request` en `src/main/mule/global.xml:18-25` que no tiene host ni puerto literales 🔎.
- Override por entorno: la spec exige que, con el host sobrescrito al arrancar (p. ej. con un parámetro `-D`), las llamadas vayan al host indicado 🔎. No se verifica con MUnit. Validado por la persona en UAT local (gate 10, 2026-12-07) sobre `v1.1.0-rc.1`; no hay evidencia de run con sello vigente, y el comportamiento en los entornos de despliegue sigue [confirmar].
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

WEATHER-5 tampoco agrega dependencias ✅: el diff del change toca sólo `src/main/mule/health.xml`, `src/test/munit/health-test-suite.xml` y la colección de Postman; `pom.xml` y `mule-artifact.json` no cambian (`git diff develop --numstat`, revisión de evidencia de WEATHER-5).

WEATHER-7 tampoco agrega dependencias ✅: el change toca `src/main/mule/global.xml`, `src/main/mule/health.xml` y `src/test/munit/health-test-suite.xml`. Sólo cambia la versión en `pom.xml`.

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

- `mvn -o test` ejecuta la suite MUnit: **53 tests** en total (9 en `weather-test-suite.xml`, 4 en `health-test-suite.xml` —`get-health-returns-up`, `get-health-time-flow-happy-path-test`, y los dos tests de error de WEATHER-7, `get-health-flow-unexpected-error-test` y `get-health-time-flow-unexpected-error-test`— y 40 en `forecast-test-suite.xml`), y el reporte de cobertura. El build falla si la cobertura de la aplicación baja de 80 % (`pom.xml:42-43`, `failBuild` activo) ✅ (configuración). El perfil del proyecto fija además 90 % para los flujos cambiados (`.mule-agents/project-profile.json:36`); el `pom.xml` no lo fuerza 🔎.
- Último build registrado: `mvn -o clean package` del release 1.2.1 (`.mule-agents/runs/weather-7-add-global-error-handler/build-log-05.txt`): **BUILD SUCCESS, 53 de 53 tests en verde** (40 forecast, 9 weather, 4 health), 0 fallos y cobertura de la aplicación 100 %. Los builds de WEATHER-5 (51 tests) y WEATHER-3 (50 tests) quedan como histórico.
- Límite de los tests de error de health (WEATHER-7): simulan el fallo mockeando `set-payload` con `MULE:EXPRESSION`, porque los flujos no tienen `flow-ref` ni conector (excepción P1 del gate 3). No prueban un error real de DataWeave en `health.xml` ✅ (`health-test-suite.xml:63` y `:94`).
- Prueba puntual con `TZ=UTC` (tarea 2.3): sólo la suite `health-test-suite.xml`, sin tests nuevos; sus 2 tests pasan y el build termina con falla de cobertura, esperada en esa corrida parcial. Registro en `.mule-agents/runs/weather-5-add-health-time-endpoint/munit-log-05.txt` y `aux/timezone-probe/`.
- El sello de la evidencia de build cubre el código actual del alcance (`src/**`, `pom.xml`, `mule-artifact.json`); la versión no entra en el sello (skill `evidence-contract`). ✅
- El test `get-current-weather-flow-no-external-calls-test` y los 9 tests de `/current` siguen en `weather-test-suite.xml` sin cambios ✅ (spec y test presentes).

Cómo correr la aplicación ❓: el repositorio no documenta cómo levantarla en un entorno compartido. Lo que sí está verificado es que el build genera el artefacto ✅ (`mvn -o clean package`, último build registrado de WEATHER-5, ver Cómo correr los tests). Desplegar y probar en un runtime 4.9.x no está verificado: ver Preguntas abiertas.

## Limitaciones
| Limitación | Efecto para consumidores y soporte | Confianza |
|---|---|---|
| Open-Meteo free API: sólo uso no comercial | Si el uso del servicio pasa a ser comercial, se requiere el plan de clientes de Open-Meteo (`customer-api.open-meteo.com` + `apikey`), fuera de alcance de WEATHER-2 | ✅ decisión Q13 (gate 3); 🔎 fuente pública (https://open-meteo.com/en/terms) |
| Cuotas de la free API: 10.000 llamadas/día, 5.000/hora, 600/min | Al agotarse, el backend responde 429 y el servicio devuelve 500 `INTERNAL_ERROR` | 🔎 |
| Sin SLA ni garantía de disponibilidad del backend | Pueden aparecer 502 `BACKEND_UNAVAILABLE` y 504 `BACKEND_TIMEOUT` sin aviso | 🔎 |
| Sin reintentos ni caché (Q12, D4) | Cada consulta hace una llamada al backend; una falla transitoria se devuelve como error | 🔎 |
| Datos sólo de Almafuerte, Córdoba | Otras ciudades responden 404 `CITY_NOT_FOUND`; agregar ciudades requiere coordenadas en `mock/cities.json` | ✅ (spec y dataset) |
| Pronóstico limitado a 7 días | `days` mayor que 7 da 400 `INVALID_DAYS`, aunque el backend admita hasta 16 | 🔎 |
| Temperaturas sin redondeo propio | `min` y `max` salen tal como los devuelve el backend | ❓ (Q7) |
| 5xx sin tipo (501, 505) dan 500 sin test | Comportamiento por revisión del catch-all; riesgo aceptado en el gate 8 | 🔎 |
| Override de properties por entorno | Validado en UAT local (gate 10, 2026-12-07); sin evidencia de run; en los entornos de despliegue [confirmar] | 🔎 |
| Conectividad HTTPS saliente en los entornos | Confirmada para el alcance local (Q21); si un entorno no tiene salida a `api.open-meteo.com:443`, `/forecast` responde 502. Entornos de despliegue [confirmar] | ❓ (Q21) |
| Trazas y datos del backend | Ningún error de `/forecast` incluye host, URL ni `reason` del backend | ✅ (spec y tests de errores, incluidos los textos exactos de los mensajes) |
| Respuesta 200 sin datos ahora da 500 (WEATHER-3) | Un consumidor que reintente ante ese 500 puede gastar cuota de Open-Meteo. Riesgo aceptado por tomas en el gate 8 (2026-12-29), registrado en `.mule-agents/governance/WEATHER-3.json` | ✅ decisión del gate 8 |
| Temperaturas no numéricas (P7, WEATHER-3) | No se validan: un valor que no es número en `temperature_2m_min` o `temperature_2m_max` pasa con 200 tal cual | ✅ riesgo aceptado en el gate 3 |
| Fecha null con temperatura (WEATHER-3) | La respuesta da 200 con `date: null` para ese día. Comportamiento preexistente | ✅ riesgo aceptado en el gate 8 |
| Hora de `/health/time` depende del reloj y de la zona horaria del servidor (WEATHER-5) | Si el reloj o la zona de la JVM están mal, `time` sale mal con 200. La app no valida NTP ni la zona, y `time` no se compara con la hora del cliente | 🔎 |
| `+00:00` en UTC verificado en una corrida puntual (WEATHER-5) | La prueba con `TZ=UTC` se hizo una vez (tarea 2.3), no en cada build; el formato con `Z` queda cubierto por el assert de formato | ✅ corrida puntual |
| Error no previsto en `/health` y `/health/time` (ERR-001, resuelto en WEATHER-7) | Responden 500 con el cuerpo de la API. Antes, el 500 de estos endpoints era `text/plain` (verificado). Que un error real expusiera el detalle se vio en un flujo de prueba con el mismo tipo de listener; en health es inferido | ✅ ERR-001 resuelto (chequeo estático, tests y spec consolidada en `openspec/specs/health/spec.md`). 🔎 El detalle expuesto antes, en health, es inferido |
| Listener HTTP nuevo sin `http:error-response` | Hereda el handler global, pero el cliente recibe la respuesta por defecto del listener, que puede mostrar detalle interno | 🔎 (`diagnosis.md`, tabla de pruebas) |
| Consumidores de `/health` y `/health/time` ante un 500 | El cuerpo del 500 cambia de texto plano a JSON. Nadie depende del 500 anterior: decisión del gate 3 (P3, 2026-12-30) | ✅ decisión del gate 3 |
| Respuesta 200 del backend con otro Content-Type (WEATHER-3) | Sólo hay test para un 200 con `application/json` que no es JSON válido; un 200 con otro Content-Type no tiene test | ✅ riesgo aceptado en el gate 8 |
| Log del runtime ante un 200 que no es JSON (WEATHER-3) | El log del runtime puede incluir el comienzo del cuerpo; la respuesta al consumidor no lo incluye. Comportamiento preexistente | ✅ riesgo aceptado en el gate 8 |

## Atribución
Weather data by [Open-Meteo.com](https://open-meteo.com/). Licencia CC-BY 4.0 ✅ (decisión Q13 del gate 3, que pide esta atribución en el README).

## Historial de cambios
| Versión | Change (OpenSpec) | Resumen |
|---|---|---|
| 1.2.1 (WEATHER-7) | `weather-7-add-global-error-handler` (WEATHER-7) | Agrega el handler global de errores (`defaultErrorHandler-ref` en `global.xml`) y el 500 en JSON de `GET /api/health` y `GET /api/health/time`: `{ code, message, correlationId, timestamp }`, sin detalle interno, registrado con `correlationId`. Los dos listeners de health llevan su propio `http:error-response`, porque el handler global solo no alcanza. Respuestas exitosas sin cambios; `/current` y `/forecast` sin cambios. Sin dependencias nuevas. 53 tests MUnit (4 de health, 2 nuevos). Gates 3, 8 y 10 aprobados el 2026-12-30; change archivado en `openspec/changes/archive/2026-12-30-weather-7-add-global-error-handler/`; specs consolidadas en `openspec/specs/health/spec.md` (nueva) y `openspec/specs/health-time/spec.md`. Nadie depende del 500 anterior: decisión del gate 3 (P3, 2026-12-30). |
| 1.2.0 (WEATHER-5) | `weather-5-add-health-time-endpoint` (WEATHER-5) | Agrega `GET /api/health/time`: 200 con `status` "UP" y `time`, la hora actual de la JVM en ISO-8601 con 3 decimales y desfase (`+00:00` en UTC, nunca `Z`). `/api/health` y los demás endpoints no cambian; sin dependencias nuevas. 51 tests MUnit (2 de health). Gates 3, 8 y 10 aprobados el 2026-12-30; change archivado en `openspec/changes/archive/2026-12-30-weather-5-add-health-time-endpoint/`; spec consolidada en `openspec/specs/health-time/spec.md`. Release `6c015be` con tag `v1.2.0-rc.1`, integrado en develop con el merge del PR #5, `5c04118` (tag `v1.2.0`). |
| 1.1.1 (WEATHER-3) | `weather-3-fix-forecast-missing-daily` (WEATHER-3) | Corrige `GET /api/weather/forecast` ante respuestas del backend sin pronóstico utilizable. Antes, sin `daily` o sin fechas respondía 200 con `days: []`, y con fechas pero sin ninguna temperatura respondía 200 con los días y `min`/`max` null. Ahora ambos casos dan 500 `INTERNAL_ERROR`. Con datos incompletos (faltan algunas temperaturas o días) sigue 200, con `min`/`max` null donde falte. Validación en `src/main/resources/dwl/has-forecast-data.dwl`. Consumidores: ninguno depende de `days: []` (gate 3) ni de días con `min`/`max` null (gate 10). 50 tests MUnit (40 de `/forecast`). Gates 3, 8 y 10 aprobados el 2026-12-29; change archivado. Release `v1.1.1` (merge del PR #3 en develop, `5bf3834`). Riesgos aceptados en Limitaciones. |
| 1.1.0 | `weather-2-add-weather-forecast-endpoint` (WEATHER-2) | Agrega `GET /api/weather/forecast` con pronóstico diario de Open-Meteo, dataset de ciudades, properties `forecast.backend.*`, errores 400/404/500/502/504 y atribución CC-BY 4.0. 28 tests MUnit con backend mockeado. Gates 3, 8 y 10 aprobados el 2026-12-07 (código congelado). Release 1.1.0 en `bab6599` con tag local `v1.1.0-rc.1`. Change archivado en `openspec/changes/archive/2026-12-07-weather-2-add-weather-forecast-endpoint/`; spec consolidada en `openspec/specs/weather-forecast/spec.md`. Commit de cierre `b791b86`, integrado en develop con el merge `172520e` (tag `v1.1.0`). |
| 1.0.0 | `weather-1-add-current-weather-endpoint` (WEATHER-1) | Agrega `GET /api/weather/current` con datos mock, errores 400/404/500 y documentación funcional. Aprobado en el gate 8 el 2026-12-05. Release `v1.0.0` (tag `v1.0.0`); change archivado en `openspec/changes/archive/2026-12-05-weather-1-add-current-weather-endpoint`. |

`GET /api/health` existía antes de WEATHER-1 (commit `ad60434`) y no tiene fila propia en el historial.

## Preguntas abiertas
Por confirmar. Los identificadores que se mencionan (ERR-001, CFG-001, ERR-003, REV-…) son marcas de los reportes de evidencia del run; ningún ticket de seguimiento está creado todavía.

### Seguimiento de cierres anteriores
- **Q21, conectividad HTTPS saliente**: confirmada para el alcance local. Falta confirmar que los entornos de despliegue pueden salir a `api.open-meteo.com:443` (truststore, proxy, firewall); sin esto, `/forecast` responde 502 en ese entorno. [confirmar] ❓
- **Evidencia de WEATHER-2 (DOC-W2-002)**: cerrada. El build de WEATHER-7 (53 de 53) cubre el código actual del alcance (`mulesoft-build.json` de `weather-7-add-global-error-handler`, sin desactualizar); el sello de WEATHER-2 (`68b7e96cfafd5751`) queda como histórico y no requiere decisión de la persona. ✅
- **Commit de cierre de WEATHER-2**: cerrado. `b791b86` (`docs(openspec): archive weather-2 forecast change`) contiene el archive, la spec consolidada y este README; llega a `origin/develop` con el merge `172520e`. ✅

### Para UAT (gate 10)
- **UAT de WEATHER-5**: validado por tomas en el gate 10 (2026-12-30). Informó que corrió la carpeta "Health" de Postman, que incluye `GET /api/health` y `GET /api/health/time`; no hay reporte de esa corrida en el repo. ✅
- **Override de properties del backend por entorno**: validado en UAT local (gate 10, 2026-12-07) sobre `v1.1.0-rc.1`. Falta confirmar el mismo comportamiento en los entornos de despliegue [confirmar]. 🔎
- **Smoke de despliegue en runtime 4.9.x** (excepción `REV7-003` del change WEATHER-1): los `exportedResources` `dw/test/*`, `MunitTools.dwl` y la stdlib de DataWeave aparecen declarados en `mule-artifact.json` del jar, pero no están físicamente en el jar `target/weather-api-1.0.0-SNAPSHOT-mule-application.jar`. Pendiente: correr el smoke y un ticket [confirmar] para excluirlos. ❓
- **Runtime de pruebas**: alinear o documentar la diferencia entre el runtime de la app (4.9.22) y el de MUnit (4.9.24), y confirmar si corresponde EE o CE. ❓
- **UAT de WEATHER-7 (gate 10)**: aprobado por tomas el 2026-12-30. No se detalló qué se comprobó, así que este README no registra resultados de UAT concretos. El 500 lo cubren los tests; no hay requests de Postman para él. ✅
- **UAT de WEATHER-3**: validado por tomas en el gate 10 (2026-12-29) sobre `v1.1.1-rc.1`. ✅
- **Test directo de `has-forecast-data.dwl`** (DWL-002, revisión estática): el archivo no tiene test propio; lo ejercen los tests de `forecast-test-suite.xml`. Confirmar si el equipo lo acepta [confirmar] ❓.

### Consumidores y uso
- ¿Qué consumidores usan `/forecast` y `/current`? ❓ Sobre `days: []`, tomas confirmó en el gate 3 de WEATHER-3 que ningún consumidor depende de esa lista vacía. Sobre días con `min` y `max` null, tomas confirmó en el gate 10 que ningún consumidor depende de ellos.
- ¿Los consumidores reintentan ante el 500 nuevo de `/forecast` y se controla el gasto de cuota de Open-Meteo? Riesgo aceptado en el gate 8 de WEATHER-3; sin seguimiento ❓.
- ¿Qué pasa con un query param repetido (`?city=a&city=b`)? No está en la spec; hoy el flujo toma un solo valor 🔎.
- Si el uso de Open-Meteo pasa a ser comercial, ¿se contrata el plan de clientes? ❓ (Q13)

### Comportamiento no especificado
- ¿Qué respuesta debe dar el servicio ante métodos distintos de GET, rutas no definidas o barra final? Hoy responde el listener por defecto ❓.
- ¿Cuándo se agregan más ciudades al mock y de dónde salen sus coordenadas? Hoy sólo Almafuerte, Córdoba ❓.
- Texto exacto de los mensajes 500, 502 y 504: cerrado ✅. `forecast-test-suite.xml` lo verifica: "Unexpected error processing the request" (500), "Weather provider unavailable" (502) y "Weather provider timed out" (504).

### Tickets y tooling
- **CFG-001** (host `0.0.0.0` literal en `src/main/mule/global.xml:14`, preexistente y fuera del alcance de WEATHER-7): ticket aparte [confirmar] ❓.
- **ERR-003** (`src/main/resources/dwl/error-response.dwl:6`, preexistente y fuera del alcance de WEATHER-7): los 400 y 404 usan `error.description` como `message`. Hoy son textos fijos de `raise-error`, sin detalle interno. Seguimiento [confirmar] ❓.
- **Alineación baseline/toolchain**: DEP-PRE-001/002/003 (mule-maven-plugin 4.10.3, MUnit 3.7.5 y runtime de test 4.9.24 frente a la app 4.9.22) y la ruta del baseline corporativo (DEP-BASELINE-SRC-001). Ticket de alineación [confirmar] ❓.
- **Tags** ✅: la lista vigente de tags se consulta con `git tag -l`; no se copia aquí para no quedar desactualizada. La política de `.mule-agents/project-profile.json` es `v{version}-rc.{n}` en la rama de ticket y `v{version}` en develop.
- **REV-TEST-HOST-001**: el host `localhost` está escrito literal en las suites de test. Ticket [confirmar] ❓.
- **Sello de evidencias (REV7-006)**: `evidence-contract` no sella los archivos sin trackear (`src/main/resources/dwl/`, `src/main/resources/mock/`, el change de OpenSpec). Ticket de tooling [confirmar] ❓.
- **Cómo levantar la aplicación en un entorno compartido** y host de despliegue: no documentados en el repositorio ❓.

<!-- manual -->
<!-- Secciones agregadas a mano: el agente no las modifica -->
<!-- /manual -->
