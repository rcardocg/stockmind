# Warehouse: revisión del esquema compartido el 16 de octubre

Actualización: el esquema completo confirmó `movimientos_inventario` y la autorización `stockmind_acceso`. La adaptación que usa únicamente tablas existentes se describe en [simple-warehouse.md](simple-warehouse.md); los bloqueos descritos abajo corresponden al motor anterior.

No se ejecutó el SQL compartido ni se modificó Supabase remoto. No se tocaron login, diseño, accesos de desarrollo ni lógica QR.

## Fallos y correcciones

- `getShelves` filtraba empresa, pero no sucursal: un usuario con permisos sobre varias sedes podía ver ubicaciones mezcladas. Ahora solicita únicamente la empresa y sucursal seleccionadas. El catálogo de productos sigue siendo por empresa; un lote no se atribuye a una sucursal a partir de su ubicación histórica.
- La consulta de auditoría de una operación ahora incluye empresa explícita, además de la clave de operación. Esto complementa RLS; no la sustituye.

## Bloqueo de despliegue

El esquema recibido no contiene `recepciones`, `recepcion_lineas`, `existencias`, `traslados`, `traslado_lineas`, `pedidos_inventario`, `inventario_operaciones`, las vistas `stock_inventario` y `reposicion_inventario`, ni columnas de clasificación/capacidad/configuración QR. El código las requiere. El listado CREATE TABLE tampoco permite determinar si existen las RPC, vistas, triggers y políticas.

Si el esquema describe la base remota completa, esa base no puede ejecutar el flujo actual. No se debe sustituir el motor transaccional por inserciones directas en `lotes` o `movimientos_inventario`: estas tablas antiguas no representan cantidades de stock. No contar lotes como unidades.

En SQL Editor de Supabase ejecutar **solo** `database/operations/warehouse_preflight.sql`. Es una inspección de metadatos, sin escrituras ni datos personales. `FALTA` identifica dependencias; `EXISTE` no garantiza que sus definiciones sean compatibles. Compartir resultados antes de aplicar cambios de base.

Las migraciones locales existentes son `20261011_inventory_flow.sql`, `20261015_organization_care.sql` y `20261016_inventory_qr.sql`. No repetirlas a ciegas: dependen entre sí, modifican permisos y la segunda también contiene cambios administrativos/clínicos. Revisar definiciones reales y preparar un despliegue o migración correctiva según lo que ya esté instalado. No asignar datos históricos automáticamente. Esta revisión no añadió ni aplicó migraciones.

## Prueba manual

1. Con una cuenta existente autorizada en dos sucursales de una misma empresa, seleccionar la primera en Mi organización y abrir Almacén → Ubicaciones. Deben aparecer solo sus estanterías.
2. Volver a Mi organización, seleccionar la segunda y abrir Ubicaciones. No deben conservarse estanterías de la primera. Verificar también los selectores de ubicación de recepción/salida, que reutilizan la misma consulta. No confirmar operaciones de prueba sobre datos de producción.
3. Abrir Recibir productos, Existencias, Trasladar productos e Historial. Si hay errores de relación/columna/RPC inexistente, ejecutar la inspección anterior; no interpretar el fallo como inventario vacío ni introducir cantidades para compensarlo.
4. En una base de prueba compatible, seguir `docs/qr-flow.md` para recepción, retiro y traslado con confirmación y auditoría. El escaneo por sí solo no cambia saldos.

Los accesos DEV permiten revisar pantallas con listas vacías y sin escrituras remotas; no demuestran persistencia. Las pruebas Flutter usan HTTP simulado o proveedores de prueba. No se verificó una operación autenticada contra Supabase remoto en esta fase.

Resultado local: 35 pruebas aprobadas (2 de filtros, 4 de warehouse, 4 de accesos DEV, 13 de QR y 12 de widgets/router). Se ejecutaron con `--concurrency=1`. Las dos pruebas nuevas fallaron inicialmente porque la respuesta HTTP simulada no incluía la petición; tras corregir el simulador, ambas pasaron. `git diff --check` sin errores. No se ejecutó PostgreSQL ni se aplicaron migraciones.
