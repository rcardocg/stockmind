# Inventario integrado de StockMind

## Diagnóstico del código y del esquema actual

Referencia: `db.md`, actualizado por el usuario el 11 de octubre de 2026. No se consultó ni modificó la base remota.

| Existente | Problema encontrado | Implementación |
|---|---|---|
| `inventario` y catálogo Flutter | Sin clasificación ni requisitos; el listado contaba lotes como stock | Configuración por producto y disponibilidad obtenida de `stock_inventario` |
| `lotes` | Mezclaba fabricante, recepción y ubicación; sin cantidad ni costo | Conserva identidad del fabricante; recepción y posiciones conservan origen, costos y cantidades |
| Registro de producto con lote inicial | Dos escrituras independientes, sin recepción ni movimiento | Registro exclusivo de catálogo; las existencias ingresan por recepción validada |
| Edición de lotes | Permitía cambiar ubicación sin movimiento | Se elimina el CRUD de lotes en la interfaz y se revocan escrituras directas |
| `movimientos_inventario` | Solicitudes de traslado, sin cantidades | Se amplía como historial común, preservando solicitudes antiguas |
| Pantalla de traslado QR | Vista previa sin persistencia | Flujo de borrador, despacho y recepción; reutiliza lector y etiquetas |
| `audit_logs` | Usuario entero incompatible con Supabase Auth UUID | Se conserva `user_id` y se agregan `actor_auth_id`, `operacion_id`; cada movimiento enlaza `audit_id` |
| Estanterías | Sin capacidad ni condiciones | Configuración, validación de compatibilidad y capacidad en servidor |

## Fuente de inventario y operaciones

`existencias` es la única fuente de saldos. Cada posición enlaza una línea de recepción; esa línea enlaza producto, lote cuando aplica e identidad individual. Cada recepción preserva fecha, proveedor, unidad, conversión y costo propios, aunque comparta lote con otra recepción.

`inventario_operar(id, accion, datos)` confirma cada acción en una transacción PostgreSQL. La clave UUID es obligatoria: repetirla con los mismos datos y usuario devuelve el resultado original; cambiar sus datos produce rechazo. Un bloqueo transaccional global serializa operaciones y validaciones de capacidad. Es una decisión conservadora de rendimiento: si crece el volumen, sustituirlo por bloqueos ordenados por producto y ubicación, conservando las pruebas concurrentes.

Las escrituras directas sobre saldos, lotes, historial y documentos operativos están revocadas para clientes. Las funciones internas tampoco son ejecutables por clientes. Catálogo y ubicaciones usan la misma RPC, con auditoría y rechazo de SKU/códigos duplicados. No se borran saldos para corregirlos.

La disponibilidad excluye reservas, cuarentena, bloqueados, tránsito, equipos asignados, lotes vencidos, productos/ubicaciones inactivos y registros no revisados. El vencimiento se evalúa con la hora del servidor en cada lectura y despacho: no depende de ejecutar una tarea programada ni de actualizar una etiqueta. Las fechas se interpretan como instantes `timestamptz`; al ingresar una fecha de vencimiento se debe indicar el instante/zona aplicable. Las fechas de mantenimiento, calibración y revisión son campos separados de tipo `date`.

Un equipo requiere una línea de cantidad base 1, identificador único, responsable y condición. Su serie es opcional. No se inventa vencimiento. Asignarlo cambia custodia y disponibilidad, sin disminuir cantidad ni sumar demanda; devolverlo lo pone en cuarentena. Condición y fechas de mantenimiento se actualizan con motivo y auditoría.

## Recepción y salidas

Una recepción incompleta puede guardarse y editarse como borrador, sin saldos. Validarla requiere proveedor, fecha, cantidad, unidad, factor de conversión, costo, producto clasificado y ubicación compatible. Sin pedido exige motivo; el responsable proviene de Auth. Medicamentos exigen lote y vencimiento; los insumos con vencimiento exigen fecha y pueden exigir lote. Los consumibles sin vencimiento no reciben fechas ficticias.

Las salidas de venta y consumo usan FEFO para productos con vencimiento y FIFO para los demás, desempató por recepción. Un lote específico fuera del orden requiere motivo; actor y motivo quedan auditados. Ninguna excepción habilita venta/consumo/despacho de vencidos, bloqueados o cuarentena. Una baja o ajuste negativo explícitos sí pueden retirar cantidades no utilizables, con motivo, preservando su historial. No pueden retirar unidades en tránsito: allí se resuelve el traslado.

Las devoluciones de venta/consumo enlazan el movimiento original, usan su costo y no pueden superar su cantidad neta de devoluciones anteriores. Ingresan a cuarentena; liberarlas exige revisión. Los ajustes positivos requieren posición/origen verificable, cantidad y motivo e ingresan a revisión. Un nuevo origen sin documentación debe registrarse primero como recepción, no atribuirse a un lote arbitrario.

## Traslados y costos

Un traslado contiene un producto y sus posiciones, pudiendo incluir varias recepciones/lotes. Borrador → tránsito → parcial → recibido; también cancelado y resuelto. Despachar mueve cantidad a posiciones de tránsito, conservando la línea original y sus identidades. Recibir confirma solo la cantidad efectivamente llegada y vuelve a verificar capacidad; un lote vencido/bloqueado durante el viaje llega bloqueado. Lo pendiente permanece en tránsito hasta recepción o resolución explícita por baja/retorno.

Cancelar un borrador no mueve stock. Cancelar un despacho requiere confirmar su retorno físico y registra una compensación al origen, en cuarentena. No se permite cancelar lo ya recibido parcialmente: se resuelve lo pendiente y se registra otro traslado para retornar lo recibido.

Transporte, embalaje y conservación se registran; son obligatorios cuando el producto tiene condiciones especiales. Los costos compartidos de recepción se distribuyen por peso/volumen/espacio total declarado por línea. El residuo numérico de la distribución se asigna a la última línea para conservar el importe compartido. El costo base por unidad se calcula como `(cantidad recibida × costo por unidad recibida + costo asignado) / cantidad base`.

El transporte se capitaliza una vez al despachar. Como cada traslado contiene un solo producto, todas sus unidades base tienen la misma base física y la distribución proporcional a cantidad equivale a distribuir por peso, volumen o espacio. La base debe declararse si existe costo. Recepciones parciales y compensaciones conservan ese costo; nunca generan otra compra. PostgreSQL usa `numeric`; las verificaciones monetarias admiten tolerancia de 0.000001 para divisiones periódicas. No hay conversión de monedas: los importes deben estar en una moneda contable común.

## Reposición

Se configuran plazo, seguridad, máximo, cobertura, alerta y criticidad. Demanda diaria = ventas + consumos de los últimos 90 días / 90. Frecuencia = días con consumo / 90; variabilidad = desviación de demanda diaria incluyendo días sin consumo. Rotación = salidas por venta/consumo en 90 días / saldo físico promedio ponderado por tiempo; los traslados no generan demanda ni alteran el saldo físico global. Sin saldo promedio verificable, la rotación es nula. Equipos quedan excluidos de recomendación y prioridad por consumo.

Punto de pedido = demanda diaria × plazo + seguridad. Se evalúa el stock que no vencerá antes de la reposición y los pendientes de pedidos confirmados. Las reservas ya están excluidas del utilizable y no se restan otra vez. Si la posición está por debajo del punto, se propone completar cobertura + seguridad, limitado por máximo y capacidad compatible medida, descontando también el espacio equivalente de los pedidos pendientes del producto. Sin medición suficiente no se presenta cantidad recomendada. La prioridad es un índice relativo explícito: `criticidad × (1 + frecuencia) × (1 + demanda diaria) × (1 + coeficiente de variación) × (1 + plazo)`; no es una clasificación clínica automática.

La vida útil del lote ofertado todavía debe verificarse al confirmar un pedido: no se conoce el vencimiento de mercancía futura y no se inventa. La recomendación se muestra como preliminar y requiere esa revisión. Pedidos confirmados se descuentan por su cantidad ya recibida, evitando contar simultáneamente esa cantidad como pedido y existencia.

## Migración y puesta en servicio

1. Respaldar la base y verificar el esquema real contra `db.md`. Este archivo no documenta triggers, permisos generales, claves foráneas adicionales ni políticas clínicas; probar también en una copia del entorno real antes de producción.
2. Aplicar una sola vez `database/migrations/20261011_inventory_flow.sql` con un rol administrador, coordinadamente con la versión Flutter. El archivo completo está dentro de una transacción; un error revierte la migración. Requiere PostgreSQL 15 o superior (`security_invoker` en vistas).
3. Configurar en Supabase Auth **app_metadata.role**, administrada exclusivamente por servidor, como `ADMIN` o `WAREHOUSE` para los usuarios autorizados. No se confía en `user_metadata`, ni se permite que un registro público se otorgue estos roles. Los roles de `profiles` usados para navegación no sustituyen esta autorización del servidor; renovar sesión/JWT tras asignar metadatos.
4. Revisar los productos heredados, que quedan `pendiente_revision`, y los lotes heredados, que quedan `revision_pendiente=true`. Las solicitudes antiguas de `movimientos_inventario` se conservan identificadas para revisión, sin atribuirles cantidades desconocidas. La migración no añade unidades a stock.
5. Revisar documentalmente cada lote y registrar las cantidades físicas verificadas mediante recepción. Un lote histórico existente impide crear un duplicado automático. Si hay múltiples filas históricas con el mismo producto/número, resolver su identidad manualmente con evidencia; el índice parcial impide confirmar dos identidades iguales. No se inventan lote, vencimiento, costo ni cantidad.
6. Configurar unidades, conversiones reales, condiciones y espacio/capacidad en la misma unidad física. Probar la operación con una cuenta autorizada, y confirmar auditoría en la copia del entorno.

Las pantallas antiguas de lotes y movimiento son entradas compatibles al mismo flujo. Catálogo abre configuración al tocar un producto; Recepciones permite recibir, revisar y validar/ubicar; Almacenamiento permite salidas y custodia; Traslados permite despachar/recibir/resolver; Movimientos permite rastrear operación/auditoría y devolver una salida; Reposición permite confirmar y cancelar pedidos. El QR del lote muestra sus posiciones actuales; un lote histórico sin revisión muestra ubicación histórica, no stock actual.

## Verificación reproducible

En PostgreSQL temporal, sin leer `.env` ni conectar Supabase:

```bash
initdb -D /tmp/stockmind-inventory-pg -A trust -U stockmind
pg_ctl -D /tmp/stockmind-inventory-pg -l /tmp/stockmind-inventory-pg.log -o '-k /tmp -p 55439 -h ""' start
python3 database/tests/run_inventory_tests.py
```

El ejecutor crea una base aislada con nombre aleatorio, aplica el esquema de prueba basado en `db.md`, migra, ejecuta escenarios y dos pruebas de concurrencia con conexiones independientes, y elimina esa base. Los datos de prueba existen solo bajo `database/tests`. El servidor temporal puede detenerse con `pg_ctl -D /tmp/stockmind-inventory-pg stop`.

Verificaciones: borrador incompleto de medicamento; FEFO contra orden de llegada; FIFO; lote vencido/cuarentena; recepción parcial y diferencias; cancelación compensatoria; equipos sin vencimiento, custodia y devolución; reintentos y salidas simultáneas; identidad compartida de lote con costos distintos; conversión de unidades; distribución de costos; transporte capitalizado una sola vez; capacidad; reserva descontada una sola vez; auditoría relacionada y permisos de clientes.

Resultado de esta ejecución: las pruebas SQL y concurrentes pasaron; las 12 pruebas Flutter de QR/interfaz pasaron; el análisis terminó sin errores ni advertencias (avisos informativos de estilo). La suite Flutter completa detectó además un fallo ajeno al flujo en `test/widget_test.dart`: el test de login monta `StockMindApp` sin `ProviderScope` y detecta un desbordamiento visual en login. No se modificó ese código.

Flutter: `flutter test --no-pub test/inventory_qr_test.dart test/ui_usability_test.dart` verifica el flujo QR integrado, reintento con la misma clave y lectores/navegación existentes. `flutter analyze --no-pub --no-fatal-infos` verifica tipos y advertencias.

## Límites pendientes

- La migración está preparada y probada localmente; **no aplicada en Supabase**. Tampoco se verificaron los triggers y las RLS del entorno real, que no aparecen en `db.md`.
- Las claves de operaciones pendientes se conservan durante la sesión y navegación; no hay cola persistente para reinicio del proceso ni operación sin conexión. Ante un cierre durante confirmación, consultar documentos/historial antes de registrar de nuevo. La idempotencia del servidor persiste mientras se reutilice la clave original.
- La demanda usa una ventana fija de 90 días y considera los pedidos confirmados pendientes, sin modelar promesas de entregas por fecha ni previsión estacional. Los compromisos implementados son reservas; no hay otro módulo independiente de compromisos comerciales documentado en `db.md`.
- La lectura recorre páginas para evitar truncar saldos por el límite REST; el historial de la interfaz aún no tiene filtros/paginación interactivos. Los montos de la UI usan números Dart; la contabilidad autoritativa utiliza `numeric` en PostgreSQL.
- No se incluyó impresión de documentos, integración automática de consumo con consultas clínicas, ni validación física de sensores/cadena de frío. El registro de conservación es documental; las recetas no se consideran automáticamente consumo.

## Uso diario del almacén

- **Recibir productos:** registra proveedor y productos; guarda el borrador, revisa requisitos y ubicación, y pulsa **Validar y ubicar**. Guardar el borrador no aumenta stock. **Ver existencias** permite continuar después de validar.
- **Existencias y salidas:** consulta disponibilidad por ubicación y registra ventas, consumos, bajas o ajustes. Despliega una existencia para ver su origen, costos, condiciones y acciones de reserva/revisión. Los equipos muestran su seguimiento individual en ese detalle.
- **Trasladar productos:** prepara un borrador, despacha y confirma la cantidad efectivamente recibida. Una recepción parcial deja pendiente el resto; resuélvelo o confirma otra recepción. Cancelar un despacho exige confirmar su retorno al origen, a cuarentena.
- **Consultar historial:** verifica movimientos y auditoría; registra devoluciones vinculadas a la salida original.
- **Reponer inventario:** revisa recomendaciones y gestiona pedidos confirmados.

Productos, ubicaciones y etiquetas QR quedan como configuración de apoyo. Crear un producto define su ficha; recibirlo incorpora existencias. Los accesos del inicio abren directamente la sección correspondiente de la misma pantalla operativa, sin crear nuevos registros ni cambiar la RPC o el esquema.
