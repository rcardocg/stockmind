# QR de inventario: implementación y prueba manual

## Arquitectura reutilizada

Se conservaron `inventario`, `lotes`, `estanterias`, `existencias`, `stock_inventario`, `inventario_operar`, `inventario_operaciones` y `audit_logs`. La cámara y la entrada manual usan el mismo lector existente. Recepciones, retiros y traslados siguen pasando por los formularios y el motor de inventario existentes; no se creó un motor paralelo.

Un QR de producto identifica el registro del catálogo/SKU. No crea un UUID por unidad física. Los equipos conservan su identificador individual y la selección de existencia existente. El QR de lote identifica al lote del fabricante, que puede tener varias recepciones y ubicaciones. Para retirarlo o trasladarlo se exige seleccionar una existencia concreta del lote; las excepciones FEFO/FIFO siguen exigiendo justificación según el motor existente.

Los valores `stockmind:v1:producto:<UUID>`, `stockmind:v1:lote:<UUID>` y `stockmind:v1:estanteria:<UUID>` son deterministas. El UUID persistido es la asociación; regenerar no inserta productos, lotes ni una segunda etiqueta. No incluyen cantidades, ubicaciones, usuarios ni credenciales. El PDF contiene identidad, no saldos susceptibles de quedar obsoletos. Exportación e impresión usan [pdf y printing](https://pub.dev/packages/printing).

## Migración necesaria

`database/migrations/20261016_inventory_qr.sql` añade `empresa.qr_tipos`, configuración administrativa auditada, creación de empresa con preferencia en una transacción y consulta QR autorizada. Depende de las migraciones de inventario y organización anteriores. No modifica esas migraciones, elimina filas ni asigna datos históricos. No se aplicó a Supabase remoto.

En una base de prueba compatible, aplicar únicamente la migración pendiente con el propietario de las funciones. No repetir las migraciones anteriores si ya están instaladas. Si faltan las tablas o funciones previas, detenerse y revisar el despliegue existente; no reconstruirlas sobre una base con datos por suposición.

La preferencia inicial de negocios existentes conserva lotes y estanterías. Un administrador puede cambiarla en **Mi organización → Configurar códigos QR**. Al registrar empresa se pregunta **¿Cómo utilizarás los códigos QR en tu inventario?**. Combinado exige al menos dos tipos. Los cambios quedan auditados; las etiquetas de un tipo deshabilitado siguen siendo consultables, pero no ofrecen nuevas operaciones QR ni generación para ese tipo.

La sesión necesita una membresía activa de inventario en la empresa/sucursal seleccionadas. Administrar una empresa no concede inventario por sí solo. El resolvedor exige ese contexto y las políticas existentes delimitan las ubicaciones autorizadas. No se cambió la segmentación existente por sucursal.

## Prueba manual principal: una sola ejecución de la app

1. Aplicar la migración nueva en una base de prueba, preparar una cuenta administradora y otra con membresía de inventario autorizada en esa misma empresa/sucursal. Se puede usar una sola cuenta con ambas membresías ya asignadas. No modificar membresías o históricos por suposición.
2. Con el administrador, seleccionar la empresa y configurar **Combinado: Productos, Lotes y Estanterías**. Volver a entrar: la preferencia debe permanecer. No deben cambiar las preferencias de otra empresa.
3. Abrir una sola instancia con `flutter run -d chrome --no-pub`. Mantener una sola pestaña. No ejecutar simultáneamente `flutter test`, `flutter analyze` ni otra compilación. Para cámara, usar localhost o HTTPS y aceptar el permiso; la entrada manual permite probar primero sin cámara.
4. Con la cuenta de inventario, crear dos estanterías de prueba A y B activas. Crear un producto medicamento con lote y vencimiento obligatorios, unidad base y condiciones compatibles con A/B. Si se usa capacidad, configurar espacio por unidad y capacidad suficiente.
5. Registrar una recepción de **10 unidades** en A con lote `QR-PRUEBA-01`, vencimiento futuro, proveedor y costo. Guardar y confirmar el borrador: todavía no hay stock operativo. **Validar y ubicar → Confirmar operación**: deben aparecer 10 disponibles en A.
6. Ir a **Etiquetas QR → Lote**, seleccionar el lote y generar. Debe mostrarse el código `stockmind:v1:lote:…`, producto, vencimiento, cantidad y A. Regenerar debe dar exactamente el mismo código. Probar **Descargar PDF** e **Imprimir** (puede usarse guardar como PDF). En móvil, la descarga utiliza el diálogo nativo para compartir/guardar.
7. Cerrar el diálogo, abrir **Leer etiqueta QR**, pegar el código completo y pulsar **Leer código**. Debe consultar el mismo lote con 10 unidades, sin crear otro lote ni movimiento. Después repetir con la cámara sobre la etiqueta si se desea validar la lectura física.
8. En el resultado, seleccionar **Registrar retiro**. Debe abrir **Registrar salida**, con el producto y lote fijados. Elegir A y la existencia del lote, cantidad **2** y motivo. Pulsar **Confirmar salida**: debe aparecer un resumen y el stock aún debe ser 10. Pulsar **Confirmar operación**: deben quedar **8**, y existir un único movimiento de consumo con auditoría del usuario, fecha y cambios. Cancelar el resumen debe dejar el stock intacto.
9. Volver a consultar el mismo QR: debe mostrar 8, conservando el mismo identificador. Recargar la app y consultar otra vez: el resultado debe seguir siendo 8.

**Si no aparece Registrar salida en el paso 8, detenerse allí.** Anotar el mensaje mostrado, el rol/contexto seleccionado y los últimos mensajes de la consola. No repetir confirmaciones ni avanzar a traslados para intentar resolverlo. La prueba integrada ya abrió ese formulario; si falla en otro entorno, revisar el mensaje y el contexto antes de avanzar.

## Segundo recorrido: traslado y escaneo combinado

Solo después de completar el retiro:

1. Desde el lote, **Preparar traslado**. Elegir A, una existencia de ese lote y escanear la etiqueta de B como destino. La lectura no debe cambiar las 8 unidades.
2. Escanear A como destino después de B: debe mostrar error, vaciar el destino y bloquear guardar. Volver a escanear B para corregirlo.
3. Cantidad 3 y motivo; guardar/confirmar borrador. Debe conservar 8 unidades en A. **Despachar** y confirmar: deben quedar 5 en A y 3 en tránsito. **Confirmar recepción**, cantidad 3 y confirmar: deben quedar 5 en A y 3 en B, total 8.
4. Consultar el QR de B: debe mostrar su contenido y capacidad. Consultar el QR del producto: debe mostrar sus lotes, cantidades, vencimiento y ubicaciones actuales. Los identificadores de etiquetas no deben cambiar con el traslado.

## Validaciones negativas, una por vez

- Código ajeno, UUID inexistente o registro de otra empresa: rechazar sin cambiar stock.
- Estantería inactiva: no generar/usar como destino operativo.
- Retiro superior a lo disponible, cantidad cero o negativa: rechazar sin movimiento ni cambio parcial.
- Medicamento sin lote/vencimiento, destino incompatible o capacidad insuficiente: la validación del motor debe impedir la incorporación/despacho correspondiente.
- Cancelar operación o escanear repetidamente: no crea movimientos.
- Cambiar a solo Productos: ocultar generación/controles QR de otros tipos; conservar consulta histórica de etiquetas anteriores y auditoría de preferencia.

## Estado de verificación y pruebas opcionales

Verificación del 2026-10-16: el reintento integrado pasó en **16 segundos**, con un solo trabajador Flutter y PostgreSQL temporal con memoria reducida. Verificó servicios reales de registro y recepción, generación determinista, lectura manual, apertura del retiro específico por lote, resumen sin escritura anticipada, confirmación, saldo de 4 a 2, un único movimiento y auditoría del usuario con valores antes/después. Una nueva consulta al mismo QR devolvió el saldo persistido. El transporte HTTP se adapta a PostgreSQL local mediante psql; no reemplaza una prueba contra PostgREST/Supabase remoto ni la cámara física.

También pasaron las pruebas SQL de configuración por empresa, permisos, lectura sin escrituras, compatibilidad histórica, retiros idempotentes, traslados y auditoría, junto con la regresión existente de organización. La suite general había pasado previamente (31 pruebas, una integración optativa omitida); no se repitió completa en este reintento. Las esperas de widgets se limitaron a 5 segundos y la liberación del cliente a 8; se conserva el límite exterior de 90 segundos que termina el grupo de procesos si no concluye. Cámara física, impresora y despliegue remoto siguen pendientes de prueba manual. El servidor temporal se detuvo al finalizar.

Para ejecutar una prueba pequeña por tu cuenta, cerrando primero la app:

```bash
flutter test --no-pub --concurrency=1 test/inventory_qr_test.dart
```

El script `python3 database/tests/run_qr_tests.py` usa únicamente PostgreSQL temporal en `/tmp:55440`; ya no lanza Flutter por defecto. `--with-ui` habilita expresamente la prueba más pesada, con límite de 90 segundos y terminación de su grupo de procesos. No es necesario ejecutarla para la prueba manual. El servidor temporal utilizado por el agente fue detenido para liberar memoria.

El commit local de recuperación incluye la base funcional que ya estaba sin confirmar, pues el QR depende de esos módulos de organización e inventario. No incluye archivos de entorno ni credenciales; estos permanecen en disco. No se hizo push.

## Archivos modificados en esta fase

- `database/migrations/20261016_inventory_qr.sql`
- `database/tests/run_qr_tests.py`
- `docs/qr-flow.md`
- `lib/models/inventory_qr.dart`
- `lib/providers/inventory_flow_provider.dart`
- `lib/repositories/inventory_flow_repository.dart`
- `lib/screens/organization/organization_screen.dart`
- `lib/screens/warehouse/inventory_flow_screen.dart`
- `lib/screens/warehouse/inventory_list_screen.dart`
- `lib/screens/warehouse/inventory_qr_screen.dart`
- `lib/screens/warehouse/qr_scanner_screen.dart`
- `lib/screens/warehouse/shelves_screen.dart`
- `lib/services/inventory_qr_export.dart`
- `lib/widgets/inventory_card.dart`
- `lib/widgets/inventory_qr_dialog.dart`
- `lib/widgets/inventory_qr_reader.dart`
- `lib/widgets/qr_configuration_dialog.dart`
- `linux/flutter/generated_plugin_registrant.cc`
- `linux/flutter/generated_plugins.cmake`
- `macos/Flutter/GeneratedPluginRegistrant.swift`
- `macos/Runner/DebugProfile.entitlements`
- `macos/Runner/Release.entitlements`
- `pubspec.lock`
- `pubspec.yaml`
- `test/inventory_qr_test.dart`
- `test/qr_postgres_flow_test.dart`
- `windows/flutter/generated_plugin_registrant.cc`
- `windows/flutter/generated_plugins.cmake`
