# Tasks — WEATHER-5

> Las tareas 1.x y 2.x son de la fase 4. Las 3.x son de la fase 9, después del gate 8. Maven se ejecuta siempre con `run-budgeted.mjs`.

## 1. Endpoint y colección (mulesoft-developer-expert, fase 4)

- [x] 1.1 En `src/main/mule/health.xml`, agregar `get-health-time-flow` según `design.md` D1 y D2: namespace `doc` en el archivo y `doc:name` descriptivo sólo en el flujo nuevo y sus componentes, sin loggers. No modificar `get-health-flow`. Verificar que el diff del archivo sólo agrega líneas y que `mvn -o package -DskipTests` termina bien.
- [x] 1.2 En `postman/weather-api.postman_collection.json`, carpeta "Health", agregar el request `GET health time` a `{{baseUrl}}/api/health/time`, con tests de 200, `status` "UP" y formato de `time`. No comparar con la hora del cliente, cuyo reloj puede diferir. Verificar que el JSON es válido y que los requests existentes no cambian.

## 2. MUnit (mulesoft-munit-creator, fase 4)

- [x] 2.1 En `src/test/munit/health-test-suite.xml`, agregar el namespace `http`, un `http:request-config` propio de la suite y un único test, `get-health-time-flow-happy-path-test`, según `design.md` D3: 200, JSON, `status` "UP", formato de `time`, hora actual y desfase de la JVM. Verificar que `get-health-returns-up` no cambia.
- [x] 2.2 Sin la aplicación levantada en el puerto 8081, ejecutar sólo `src/test/munit/health-test-suite.xml` con `run-budgeted.mjs ... -- mvn -o test -Dmunit.test=health-test-suite.xml`, que ignora la falla si es sólo de cobertura. Después, la suite completa una vez. Verificar 51 tests en verde (40 forecast, 9 weather, 2 health), cobertura de aplicación ≥ 80 % y de `get-health-time-flow` ≥ 90 %. Si la cobertura exigiera otro test, detenerse y avisar a tomas antes de agregarlo.
- [x] 2.3 Repetir la corrida de `src/test/munit/health-test-suite.xml` de 2.2 con `TZ=UTC` en el entorno de `run-budgeted.mjs` y el puerto 8081 libre (`design.md` D4). Prueba puntual: sin tests nuevos ni cambios en `pom.xml`.
  - Confirmar la zona consultando la JVM de MUnit mientras corre: ubicar su PID con `jcmd -l` (no es el de Maven) y leer `user.timezone` con `jcmd <pid> VM.system_properties`. La propiedad aparece recién cuando la JVM usa la zona por primera vez: si falta, repetir la consulta.
  - No sirven como prueba el `user.timezone` del reporte surefire, que es de la JVM de Maven, ni los timestamps del log, que salen siempre con `Z`.
  - Verificar que los 2 tests pasan y guardar en la evidencia el PID, el comando y la zona leída. Si la JVM no está en UTC o no se pudo confirmar, informarlo sin cambiar el `pom.xml`.

## 3. Documentación y versión (fase 9)

- [x] 3.1 En `README.md` (mulesoft-functional-doc), documentar `GET /api/health/time` (respuesta, formato y zona de `time`, `+00:00` en UTC), el flujo nuevo, los 51 tests y la entrada 1.2.0 del historial. Actualizar también "tres recursos" (`README.md:8`), que pasan a ser cuatro, y las citas a `health.xml:9-12` (`README.md:39` y `README.md:128`), que se desplazan por el namespace `doc`. Verificar que coincide con `specs/health-time/spec.md` y con `src/main/mule/health.xml`.
- [x] 3.2 Versión 1.1.1 → 1.2.0 en `pom.xml` y `src/main/resources/properties/app-config.yaml` (mulesoft-release-manager, con confirmación de tomas). Verificar que ambos archivos coinciden y que sólo cambia la versión.

## Workflow follow-up

- Correr el audit antes de archivar, como pidió tomas.
- Archivar el change sólo después del gate 10 y validar con `openspec validate --specs --strict`.
