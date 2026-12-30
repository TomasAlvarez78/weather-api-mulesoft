# Tasks — WEATHER-7

> Las tareas 1.x y 2.x son de la fase 4. Las 3.x son de la fase 9, después del gate 8. Maven se ejecuta siempre con `run-budgeted.mjs`.

## 1. Manejo de errores (mulesoft-developer-expert, fase 4)

- [x] 1.1 En `src/main/mule/global.xml`, agregar el namespace `ee`, `global-error-handler` y la `<configuration>` que lo referencia, según `design.md` D1. Verificar que las configuraciones HTTP existentes no cambian.
- [x] 1.2 En `src/main/mule/health.xml`, agregar `http:error-response` a los dos listeners (`get-health-flow` y `get-health-time-flow`), según `design.md` D2. Verificar que los `set-payload` no cambian, que `weather.xml` y `forecast.xml` no tienen diff, que ERR-001 ya no aparece en los chequeos estáticos y que `mvn -o package -DskipTests` termina bien.

## 2. MUnit (mulesoft-munit-creator, fase 4)

- [x] 2.1 En `src/test/munit/health-test-suite.xml`, agregar exactamente dos tests, `get-health-flow-unexpected-error-test` y `get-health-time-flow-unexpected-error-test`, según `design.md` D3 y la forma de forzar el error aprobada en el gate 3 (D4). Verificar que los dos tests existentes no cambian.
- [x] 2.2 Sin la aplicación levantada en el puerto 8081, ejecutar `src/test/munit/health-test-suite.xml` con `run-budgeted.mjs ... -- mvn -o test -Dmunit.test=health-test-suite.xml`, que ignora la falla si es sólo de cobertura. Después, la suite completa una vez. Verificar 53 tests en verde (40 forecast, 9 weather, 4 health), cobertura de aplicación ≥ 80 % y de los flujos de health ≥ 90 %. Si hiciera falta otro test, detenerse y avisar a tomas antes de agregarlo.

## 3. Documentación y versión (fase 9)

- [x] 3.1 En `README.md` (mulesoft-functional-doc), actualizar lo siguiente y verificar que coincide con las specs del change y con el código:
  - Respuesta 500 de los dos endpoints de health, handler global y necesidad de `http:error-response` en cada listener nuevo.
  - 53 tests y entrada 1.2.1 del historial.
  - ERR-001 resuelto en todas sus menciones; CFG-001 sigue abierto.
  - Citas a líneas de `global.xml`, `health.xml` y `health-test-suite.xml` que se hayan desplazado.
  - Sin push, merge ni tag final como pendientes.
- [x] 3.2 Versión 1.2.0 → 1.2.1 en `pom.xml` y `src/main/resources/properties/app-config.yaml` (mulesoft-release-manager, con confirmación de tomas). Verificar que ambos archivos coinciden y que sólo cambia la versión.

## Workflow follow-up

- Correr el audit antes de archivar y después de `close`, como pidió tomas.
- Archivar el change sólo después del gate 10 (crea `openspec/specs/health/spec.md` y actualiza `openspec/specs/health-time/spec.md`) y validar con `openspec validate --specs --strict`.
