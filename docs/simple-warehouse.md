# Almacén sobre el esquema existente

El esquema compartido contiene `inventario`, `lotes`, `estanterias` y `movimientos_inventario`, pero no el motor de recepciones/existencias del flujo anterior. El modo de organización `solo_consulta` ahora abre una pantalla de Productos, Lotes y Operaciones que utiliza `warehouse_simple`. No se modifica el modo de organización ni se habilitan las funciones del motor anterior.

El SQL se entrega directamente en la conversación, para ejecución manual en Supabase. No hay migración nueva ni ejecución remota. Antes de ejecutar ese SQL, la pantalla informa que falta configurar la función; ese error no se interpreta como una lista vacía.

- Productos: código, nombre, tipo, unidad y categoría opcional. Un producto con cantidades registradas conserva tipo y unidad para no reinterpretar sus saldos.
- Lotes: producto, proveedor, referencia de lote o serie, cantidad en la unidad del producto, ubicación, fecha de operación, especificaciones y condiciones. Medicamentos e insumos con vencimiento requieren fecha de caducidad. Cada equipo se registra con cantidad 1 y su serie/especificaciones.
- Operaciones: ingreso, salida o traslado entre ubicaciones de la sucursal seleccionada. Una operación con fecha futura queda pendiente, sin reservar stock; se ejecuta o cancela manualmente. Un traslado parcial descuenta el origen y crea una posición de lote en destino, conservando proveedor, referencia y especificaciones. El nuevo ID permite identificar esa posición por QR.
- Lotes históricos: `cantidad` permanece NULL. No se deducen unidades ni se atribuyen datos sin empresa/ubicación. Solo pueden moverse cantidades conocidas. No se introduce una conciliación automática.
- Guardado: saldo, movimiento y auditoría forman una transacción. Cada comando tiene un ID estable; repetir la misma solicitud devuelve el resultado original. Las operaciones que compiten por un lote se serializan con bloqueo de fila.
- Acceso: se reutiliza `stockmind_acceso`. El SQL habilita RLS para las cuatro tablas de almacén y políticas de lectura. No añade políticas de escritura directa; las operaciones se realizan por RPC. La función valida empresa, sucursal, membresía, producto y ubicación. No cambia políticas de clínica ni organización. El trigger de auditoría protege los recibos de reintento frente a escrituras de clientes.

QR conserva la consulta existente y muestra cantidad, proveedor y especificaciones cuando están presentes. Las operaciones del flujo sencillo se registran desde Almacén.

## Verificación reproducible

Guardar el SQL entregado en un archivo temporal y ejecutar:

```bash
python3 database/tests/run_simple_warehouse_tests.py /tmp/stockmind-simple-warehouse.sql
flutter test --no-pub test/simple_warehouse_test.dart test/warehouse_flow_test.dart test/warehouse_scope_test.dart test/inventory_qr_test.dart test/widget_test.dart --concurrency=1
```

El script PostgreSQL utiliza únicamente el socket local `/tmp`, puerto 55441, crea una base desechable y la elimina al terminar. Reproduce el esquema y los CHECK compartidos; prueba reejecución del SQL, cantidades, programación, cancelación, permisos, concurrencia, reintentos y rollback de auditoría. No conecta con Supabase.

La persistencia remota solo quedará verificada cuando el usuario ejecute el SQL y registre una operación autenticada desde la app actualizada.
