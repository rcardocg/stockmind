# Almacén — fase 1: Dashboard Bento

Se sustituyó únicamente la entrada de Almacén por una composición Bento Clinical Premium. Conserva el Application Shell, sus datos de empresa/sucursal y la preferencia global Light/Dark/System. No hay cambios de base de datos, SQL, modelos, servicios, repositorios, permisos, cantidades ni formularios. Se conservaron los cambios locales existentes.

## Datos y alcance

- Modo simple: se reutiliza `simpleWarehouseProvider` → `warehouse_simple(consultar)`. Los indicadores cuentan los registros devueltos de productos (catálogo de empresa), lotes (sucursal) y movimientos del período. No se interpreta un fallo de RPC como cero.
- Vencimientos simples: desde hoy hasta 30 días después, ambos extremos incluidos, en orden ascendente; se excluyen fechas ausentes, inválidas y vencidas. Se muestran hasta cuatro lotes y acceso al listado original. No se deducen cantidades ni se declara saludable el inventario con fechas incompletas.
- Movimientos del período: fechas válidas desde el inicio de hace 29 días hasta el fin de hoy. En modo simple usa `fecha_operacion`; en el integrado, `solicitado_en`. Las operaciones futuras permanecen en el historial con su estado real y no incrementan este indicador.
- Modo integrado: se reutiliza la consulta paginada existente `inventoryFlowRowsProvider('movimientos_inventario')`, con alcance empresarial explícito. Los resúmenes de productos, lotes y vencimientos por sucursal permanecen informativos: el catálogo empresarial y los lotes del motor no constituyen un saldo fiable de esa sucursal.
- Actividad: hasta cinco operaciones ordenadas por fecha disponible; se conservan tipo, cantidad, estado, lote, fecha, ubicaciones, motivo, especificaciones y responsable cuando existen. El historial original mantiene la información completa y sus controles. Las referencias sin nombre disponible conservan su identificador.
- Carga, error y ausencia de registros tienen estados separados. Actualizar o reintentar vuelve a consultar el proveedor existente; no escribe operaciones. No se da por instalado el backend: un fallo conserva los estados de error.

## Rutas reutilizadas

| Acceso | Ruta | Destino conservado |
| --- | --- | --- |
| Inicio | `/warehouse/home` | Nuevo dashboard en los dos modos. Se excluyó esta ruta de la redirección general a las pestañas simples. |
| Nuevo movimiento | `/warehouse/register-movement` | Operaciones simples, pestaña 2; traslados del flujo integrado, pestaña 2. Se conservan sus formularios actuales. |
| Consultar inventario | `/warehouse/stock` | Lotes simples, pestaña 1; existencias integradas, pestaña 1. |
| Leer etiqueta QR | `/warehouse/qr` | Pantalla existente de etiquetas, desde donde se pulsa el lector existente. No se alteró el flujo ni el ciclo de cámara. |
| Productos | `/warehouse/inventory` | Productos simples, pestaña 0; catálogo integrado. |
| Lotes / Ver lotes | `/warehouse/lots` | Lotes simples, pestaña 1; recepciones integradas. |
| Operaciones / Ver historial | `/warehouse/history` | Operaciones simples, pestaña 2; historial integrado, pestaña 3. |
| Registrar producto | `/warehouse/register-product` | Pantalla existente según el modo. |
| Ubicaciones | `/warehouse/shelves` | Pantalla existente según el modo. |
| Reposición | `/warehouse/replenishment` | Reposición integrada, pestaña 4. |

`SimpleWarehouseScreen` conserva Productos/Lotes/Operaciones y todos sus callbacks. No se eliminó ninguna pantalla ni ruta. No se comenzó la reorganización de Configuración ni el formulario unificado de movimientos.

## Comparativas de navegador

Capturas locales de Chromium sobre la aplicación web debug. Antes y después usan el acceso DEV WAREHOUSE existente, cuyo repositorio devuelve listas vacías: muestran estados vacíos/informativos, sin agregar registros de demostración. No certifican datos, instalación de RPC ni permisos de Supabase remoto. La variante simple con datos, carga y fallo se verifica con fixtures aisladas en pruebas de widgets.

| Resolución | Claro antes | Claro después | Oscuro antes | Oscuro después |
| --- | --- | --- | --- | --- |
| 1440 × 900 | [Antes](before/1440x900-light.png) | [Después](after/1440x900-light.png) | [Antes](before/1440x900-dark.png) | [Después](after/1440x900-dark.png) |
| 1280 × 800 | [Antes](before/1280x800-light.png) | [Después](after/1280x800-light.png) | [Antes](before/1280x800-dark.png) | [Después](after/1280x800-dark.png) |
| 768 × 1024 | [Antes](before/768x1024-light.png) | [Después](after/768x1024-light.png) | [Antes](before/768x1024-dark.png) | [Después](after/768x1024-dark.png) |
| 390 × 844 | [Antes](before/390x844-light.png) | [Después](after/390x844-light.png) | [Antes](before/390x844-dark.png) | [Después](after/390x844-dark.png) |

También se capturaron [los paneles inferiores en móvil](after/390x844-dark-details.png) y el tema Sistema siguiendo las preferencias del navegador en [oscuro](after/1440x900-system-dark.png) y [claro](after/1440x900-system-light.png). El desplazamiento se conserva durante los cambios de tema/tamaño.

Los [resultados de Chromium](after/browser-results.json) no registran excepciones ni desbordamientos Flutter. El ancho del documento coincide con cada viewport. Se inspeccionaron visualmente escritorio y móvil, claro/oscuro. La cuadrícula adapta sus columnas al ancho y al tamaño del texto; los paneles de actividad y vencimientos se apilan cuando no hay espacio.

## Archivos de esta fase

- [warehouse_home_screen.dart](../../lib/screens/warehouse/warehouse_home_screen.dart): presentación y derivación de los indicadores sobre consultas existentes.
- [warehouse_bento.dart](../../lib/widgets/warehouse_bento.dart): paneles e indicadores reutilizables.
- [theme.dart](../../lib/config/theme.dart): decoración, gradiente semántico y tipografía de indicadores Bento; se conservan las modificaciones previas del tema.
- [app_router.dart](../../lib/navigation/app_router.dart): excepción de `/warehouse/home` en modo simple; mantiene el resto de la resolución y autorización.
- [warehouse_dashboard_test.dart](../../test/warehouse_dashboard_test.dart): 21 pruebas de ambos modos, cuatro tamaños, ambos temas, texto ampliado, fechas límite e inválidas, error/reintento y accesos.
- [warehouse_flow_test.dart](../../test/warehouse_flow_test.dart): expectativas de navegación actualizadas al Bento y conteo del período integrado.
- [profile_routing_test.dart](../../test/profile_routing_test.dart): inicio de inventario en el dashboard y acceso posterior a las operaciones simples.
- Este informe y sus capturas; los demás archivos modificados que ya existían al comenzar no forman parte de esta fase.

## Validación

`flutter build web --debug --no-pub --no-web-resources-cdn`: aprobado.

`flutter analyze --no-pub --no-fatal-infos`: aprobado sin errores ni advertencias; 212 avisos informativos del proyecto, ninguno en los archivos nuevos del dashboard.

Pruebas de Almacén y presentación: **71 aprobadas**. Comando:

```bash
flutter test --no-pub test/warehouse_dashboard_test.dart test/simple_warehouse_test.dart test/warehouse_flow_test.dart test/warehouse_scope_test.dart test/inventory_qr_test.dart test/clinical_premium_remaining_test.dart test/application_shell_test.dart --concurrency=1
```

La suite adicional `test/profile_routing_test.dart` comprueba también el perfil inventario con sesión HTTP simulada y la navegación a las operaciones simples. Mantiene tres fallos fuera del dashboard: `loads the assigned profile automatically: medico` espera el antiguo texto combinado de empresa/clínica; `loads the assigned profile automatically: lector` espera “Mi organización”; `a doctor with multiple clinics chooses the assigned clinic` no encuentra un elemento. No se cambiaron las pantallas clínicas ni sus expectativas para resolverlos dentro de esta fase.

No se realizaron commits ni se ejecutó SQL remoto.
