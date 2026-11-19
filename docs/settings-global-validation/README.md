# Configuración global — MVP Clinical Premium

Se implementó el MVP completo autorizado: Mi cuenta, Apariencia, Administración según permisos, Formularios de especialidades cuando corresponde y Acerca de StockMind. Se retiraron las categorías futuras de la propuesta interrumpida. La ruta global `/settings` y el Application Shell se conservan.

## Arquitectura

Flutter utiliza Riverpod. La fuente de identidad sigue siendo `authProvider`; la empresa, sucursal y membresía efectivas siguen en `organizationContextProvider`, coordinadas con `OrganizationRepository.current` por los flujos existentes. No se añadieron consultas de perfil ni consultas por tarjeta.

`userPresentationProvider` es una proyección de solo lectura de esos proveedores y del acceso DEV existente. Conserva las referencias originales, sin otro StateProvider, caché, autenticación ni contexto de organización persistido. Proporciona identidad, contexto activo y capacidades derivadas. Si falta el usuario, no expone una organización anterior. Cuando el selector existente limpia o sustituye la empresa/sucursal, la proyección se recalcula y las opciones se actualizan.

No existe `GlobalHeroBanner` en este checkout. Un banner posterior puede consumir esta misma proyección sin añadir consultas. No se creó ni modificó el Shell para introducirlo.

La pantalla separa la lectura de proveedores de los componentes visuales. Reutiliza `ClinicalContent`, `AdaptiveClinicalPanels`, `ThemeModeSelector`, `AppTheme.bentoDecoration` y los tokens de `AppTheme`. No se modificó el tema ni se añadieron dependencias.

## Navegación y permisos

| Sección / acción | Condición real | Destino conservado |
| --- | --- | --- |
| Mi cuenta | Usuario disponible en `authProvider`; DEV se identifica explícitamente como visualización | Nombre y correo existentes; sin nuevas consultas |
| Recuperar contraseña | Misma identidad autenticada antes y después de confirmar | Petición existente de Supabase Auth; correo del usuario actual |
| Cerrar sesión | Usuario autenticado | `AuthNotifier.logout()` y `/login`; el listener existente de `StockMindApp` limpia el contexto al recibir `signedOut` |
| Iniciar sesión | Sin usuario y fuera de DEV | `/login` |
| Apariencia | Disponible globalmente, también sin sesión | Selector existente Claro/Oscuro/Sistema y su persistencia local |
| Administración de empresa | `organization.administrador` | `/admin/dashboard`: panel existente de empresa, sucursales, personal, membresías y especialidades |
| Productos y catálogo | `organization.warehouse` | `/warehouse/inventory` |
| Ubicaciones | `organization.warehouse` | `/warehouse/shelves` |
| Generar etiquetas QR | `organization.warehouse` | `/warehouse/qr`, pantalla existente de generación; se conserva su contenido actual |
| Formularios de mis especialidades | `organization.medico && organization.clinicaDisponible` | `/clinic/forms`: plantillas, campos y versiones; mantiene validaciones de servidor |
| Acerca de StockMind | Disponible globalmente | Nombre, descripción y versión declarada en el proyecto |

Las capacidades no se deducen del `UserRole.ADMIN` general. Un administrador empresarial no recibe herramientas de Almacén salvo que `OrganizationContext.warehouse` lo permita. La propiedad existente incluye el administrador en modo simple y el rol `inventario`; se respeta sin reinterpretarla. Secretaría, lector y administración de sucursal no reciben administración empresarial por pertenecer al mismo módulo.

En DEV se conservan las autorizaciones de presentación del router: ADMIN puede explorar administración y catálogos; WAREHOUSE, catálogos; CLINIC no recibe el editor real de formularios. No se muestra el usuario local de DEV como una cuenta autenticada. La autorización de las operaciones permanece en el router y el servidor; la visibilidad no la sustituye.

En modo simple los destinos de productos y ubicaciones siguen resolviéndose a las pestañas existentes. No se duplicaron formularios ni se movieron movimientos, lectura QR o actividad clínica a Configuración. El destino QR mantiene su lector existente, pero Configuración solo añade el acceso de generación. La gestión empresarial de formularios conserva su entrada dentro del panel de organización; no se creó un acceso directo que el router no autoriza para administradores sin membresía médica.

## Cuenta y límites del MVP

La recuperación se extrajo del Login activo a `requestPasswordRecovery`, compartida con Configuración. Conserva la llamada Auth, `AUTH_REDIRECT_URL`, `stockmind_recovery=1` y la eliminación del fragmento. No se conecta la pantalla heredada de `features/auth`, que usa un servicio simulado. Se comprueban confirmación, carga, error y cambio de identidad antes de enviar; los mensajes de una petición anterior no se atribuyen a otra cuenta.

No existe un flujo activo de edición de datos personales ni una pantalla autónoma de cambio de contraseña para la sesión normal. No se inventaron. El enlace de recuperación continúa usando el retorno y la actualización de contraseña del Login existente; el cambio obligatorio de contraseña temporal sigue en su pantalla actual.

La versión visible es la **versión del proyecto**, `1.0.0`, obtenida de la constante existente y coincidente con `pubspec.yaml` (`1.0.0+1`). No se presenta como detección de la versión instalada: no hay un proveedor de metadatos de compilación. No se encontraron enlaces de soporte ni documentos legales configurados; se omitieron.

Quedan fuera: notificaciones, redes sociales, idiomas, densidad, tamaño de fuente, caché avanzada, sesiones/MFA y nuevos servicios. Sin SQL, tablas, migraciones, cambios de permisos ni de reglas de negocio. No se realizaron commits.

## Comparativas

Capturas de Chromium sobre Flutter web debug. Se utiliza el acceso DEV ADMIN existente para comparar sin credenciales ni acceso a datos remotos. La identidad autenticada y la matriz de permisos se verifican en pruebas aisladas; las capturas no prueban la instalación del backend.

| Resolución | Claro antes | Claro después | Oscuro antes | Oscuro después |
| --- | --- | --- | --- | --- |
| 1440 × 900 | [Antes](before/1440x900-light.png) | [Después](after/1440x900-light.png) | [Antes](before/1440x900-dark.png) | [Después](after/1440x900-dark.png) |
| 1280 × 800 | [Antes](before/1280x800-light.png) | [Después](after/1280x800-light.png) | [Antes](before/1280x800-dark.png) | [Después](after/1280x800-dark.png) |
| 768 × 1024 | [Antes](before/768x1024-light.png) | [Después](after/768x1024-light.png) | [Antes](before/768x1024-dark.png) | [Después](after/768x1024-dark.png) |
| 390 × 844 | [Antes](before/390x844-light.png) | [Después](after/390x844-light.png) | [Antes](before/390x844-dark.png) | [Después](after/390x844-dark.png) |

También: [detalle inferior móvil](after/390x844-dark-details.png), Sistema en [claro](after/1440x900-system-light.png) y [oscuro](after/1440x900-system-dark.png). Los [resultados del navegador](after/browser-results.json) registran las excepciones y desbordamientos detectados.

## Archivos de esta entrega

- [settings_screen.dart](../../lib/screens/settings/settings_screen.dart): portada, componentes de categoría, acciones de cuenta y accesos administrativos.
- [user_presentation_provider.dart](../../lib/providers/user_presentation_provider.dart): proyección reutilizable sin consultas ni estado propio.
- [password_recovery.dart](../../lib/utils/password_recovery.dart): petición de recuperación extraída del Login activo.
- [login_screen.dart](../../lib/screens/auth/login_screen.dart): reutiliza la misma petición, conservando sus mensajes y reglas.
- [settings_screen_test.dart](../../test/settings_screen_test.dart): matriz de tamaños y texto al 200 %, persistencia y navegación de vuelta.
- [settings_permissions_test.dart](../../test/settings_permissions_test.dart): capacidades, contexto vacío/cambiado, rutas, cuenta, recuperación y logout.
- [application_shell_test.dart](../../test/application_shell_test.dart): comprueba que un contexto de organización sin perfil autenticado no expone herramientas; conserva el rechazo del router.
- Este informe y sus capturas. Los demás archivos previamente modificados se conservaron.

## Comandos y resultados

Evaluación: `git status --short`, lectura de instrucciones/documentación, inspección de proveedores, router, Auth, organización, temas y componentes. No fue necesario `flutter pub get` ni modificar `pubspec.yaml`/lockfile. `dart format` se limitó a los archivos de esta entrega. `git diff --check` aprobado.

Análisis: `flutter analyze --no-pub --no-fatal-infos`, sin errores ni advertencias. Se conservan los 212 avisos informativos iniciales.

Pruebas del MVP, tema y Shell: **63 aprobadas**.

```bash
flutter test --no-pub test/settings_screen_test.dart test/settings_permissions_test.dart test/clinical_premium_theme_test.dart test/application_shell_test.dart --concurrency=1
```

Regresión de Clínica, Almacén y autenticación: **89 aprobadas y 7 fallos que coinciden con el registro inicial**.

```bash
flutter test --no-pub test/warehouse_dashboard_test.dart test/simple_warehouse_test.dart test/warehouse_flow_test.dart test/warehouse_scope_test.dart test/inventory_qr_test.dart test/clinical_premium_remaining_test.dart test/profile_routing_test.dart test/widget_test.dart --concurrency=1
```

Fallos existentes, sin ampliar este MVP para alterar otras pantallas:

- Perfiles médico y lector esperan textos del Shell anterior (`Hospital real · Clínica Central` y `Mi organización`).
- Selección de clínica del médico con varias sedes no encuentra el elemento esperado.
- Cuatro pruebas antiguas de cambio de contexto, médico/inventario a 360/1280 px: esperan controles/textos anteriores; inventario espera tres etiquetas `No disponible por sucursal`, sustituidas en la fase Bento anterior.

Compilación: `flutter build web --debug --no-pub --no-web-resources-cdn`, aprobada. Navegador: Chromium local mediante CDP; bloquea solicitudes externas y captura las cuatro resoluciones y ambos temas. No se realizaron llamadas a Supabase durante la validación visual ni envíos reales de recuperación; las pruebas Auth usan transporte aislado.

Resumen verificable: [validation-results.json](validation-results.json). Se inspeccionaron visualmente las capturas finales de escritorio y móvil; Chromium no detectó excepciones ni desbordamientos, y el ancho del documento coincide con cada viewport.
