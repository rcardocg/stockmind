# Panel Administrador · Mi organización

## Arquitectura visual

El panel conserva `OrganizationScreen` y su carga de organización. `OrganizationOverview` presenta un hero y tres indicadores derivados del snapshot que ya carga la pantalla. No existe `GlobalHeroBanner` en el árbol actual; el banner usa `AppTheme.bentoDecoration`, tipografía y espaciado existentes. No se modifica el tema.

`OrganizationManagementSection` mantiene sus métodos de registro y formularios. Su presentación usa `WarehouseBentoCard` y `AdaptiveClinicalPanels`: dos columnas de proporción 3:2 en escritorio amplio, dos columnas naturales cuando caben y una columna en móvil o con texto ampliado. Agrupa sedes, personal/membresías, bodegas y configuración empresarial. Los callbacks de invitación, revocación, estado de membresía, QR y especialidades pasan como widgets desde la pantalla original.

El selector de contexto conserva su comportamiento y dispone empresa/sucursal en paralelo cuando hay espacio. El nombre de empresa aparece en el hero solamente cuando no lo muestra el header global. El perfil autorizado permanece en el hero.

“Atender como médico” mantiene el flujo existente de asignación con la misma cuenta, ahora en el bloque contextual Módulo Clínico. El acceso a pacientes exige el contexto médico existente. Almacén y Clínica se abren desde la navegación global; en móvil se añade una barra de módulos únicamente al panel con acceso a organización. El botón de Configuración del header se oculta en el panel móvil cuando ya está disponible en esa barra, para evitar duplicarlo. En la navegación lateral, el acceso clínico inicial se identifica como Módulo Clínico. No cambian destinos ni guards. Se comprobó además que los métodos existentes de organización y gestión conservan su contenido; sus cambios se limitan a presentación y a los parámetros visuales del widget.

## Datos y permisos

- Los indicadores filtran empresa activa y registros activos ya cargados. Personal cuenta usuarios distintos con membresía activa **visibles en esta carga**. El texto advierte que puede ser una lista parcial: las RPC actuales pueden devolver solo las membresías del usuario.
- Clínicas/sucursales y bodegas se distinguen por `tipo_sede`. Si falta ese campo, ambos desgloses muestran `—`, junto al número de sedes visibles y una explicación. No se asume un tipo histórico ni se inventan totales o tendencias.
- En desarrollo o sin una carga válida no se muestran ceros ficticios. Una carga vacía válida sí produce cero. Las tarjetas no consultan servicios.
- Administración sigue dependiendo de la membresía empresarial activa del usuario. No se conceden permisos clínicos por administrar. Se respetan `medico`, `warehouse`, `salud`, `clinicaDisponible`, `baseSchema` y las condiciones previas de cada callback.
- Los tres destinos heredados `/admin/dashboard`, `/admin/users` y `/admin/clinics` siguen resolviendo a `OrganizationScreen`. Se conservan `RouteNames.CLINIC_HOME`, `RouteNames.WAREHOUSE_HOME`, `RouteNames.settings`, `OrganizationFormsScreen`, `StaffAgendaScreen` y los diálogos originales. El acceso duplicado de desarrollo “Abrir almacén/clínica” se sustituye por esos mismos destinos globales.

## Archivos de esta entrega

- `lib/screens/organization/organization_screen.dart`: composición, filtros de resumen y agrupación de callbacks existentes.
- `lib/screens/organization/organization_management_section.dart`: disposición Bento de los registros y formularios existentes.
- `lib/screens/organization/organization_overview.dart`: nuevo resumen de presentación sin acceso a servicios.
- `lib/widgets/application_scaffold.dart`: integración mínima de navegación móvil del panel y nombre del acceso clínico inicial. Este archivo ya estaba sin seguimiento al iniciar la tarea.
- `test/admin_dashboard_test.dart`: tamaños/temas, desarrollo, cifras visibles y estados vacío/cargando/no disponible/sin clasificación.
- `test/profile_routing_test.dart`: empresa autorizada en tamaños/temas, ausencia de consultas por tarjeta, error y reintento; selector de menú acotado para distinguirlo de la nueva lista de sedes.
- `test/development_access_test.dart`, `test/ui_usability_test.dart`: selección de almacén desde la navegación global.
- Esta carpeta: documentación, evidencias y capturas. Todos los demás cambios locales anteriores se conservan.

## Capturas comparativas

Las capturas de navegador son de **DEV ADMIN**, sin sesión ni datos de empresa. Los indicadores no disponibles son intencionales. No representan validación de una organización remota. Las pruebas widget adicionales sí ejercitan una sesión autorizada con transporte aislado y registros de prueba; esos datos no entran en producción.

| Tamaño | Claro anterior | Claro posterior | Oscuro anterior | Oscuro posterior |
|---|---|---|---|---|
| 1440 × 900 | [Antes](before/1440x900-light.png) | [Después](after/1440x900-light.png) | [Antes](before/1440x900-dark.png) | [Después](after/1440x900-dark.png) |
| 1280 × 800 | [Antes](before/1280x800-light.png) | [Después](after/1280x800-light.png) | [Antes](before/1280x800-dark.png) | [Después](after/1280x800-dark.png) |
| 768 × 1024 | [Antes](before/768x1024-light.png) | [Después](after/768x1024-light.png) | [Antes](before/768x1024-dark.png) | [Después](after/768x1024-dark.png) |
| 390 × 844 | [Antes](before/390x844-light.png) | [Después](after/390x844-light.png) | [Antes](before/390x844-dark.png) | [Después](after/390x844-dark.png) |

También se capturan Sistema con preferencias de plataforma clara/oscura y una vista móvil desplazada. `before/browser-results.json` y `after/browser-results.json` registran excepciones, desbordamientos y solicitudes externas. El script Chromium bloquea las solicitudes externas y no accede a Supabase.

## Validación

Comandos ejecutados (sin instalar dependencias):

```bash
git status --short
dart format lib/screens/organization/organization_screen.dart lib/screens/organization/organization_management_section.dart lib/screens/organization/organization_overview.dart lib/widgets/application_scaffold.dart test/admin_dashboard_test.dart test/profile_routing_test.dart test/development_access_test.dart test/ui_usability_test.dart
git diff --check
flutter analyze --no-pub
flutter build web --debug --no-pub --no-web-resources-cdn
flutter test --no-pub test/admin_dashboard_test.dart test/profile_routing_test.dart test/staff_registration_test.dart test/base_schema_test.dart test/development_access_test.dart test/ui_usability_test.dart test/application_shell_test.dart test/settings_permissions_test.dart --concurrency=1
node docs/admin-dashboard-validation/capture.mjs # ejecutado como /tmp/stockmind-admin-review.mjs
```

Las ejecuciones Flutter/Dart que necesitan la caché externa del SDK se hicieron con los permisos autorizados. El primer análisis dentro del sandbox falló al escribir esa caché; se repitió con el permiso correspondiente.

La copia temporal `/tmp/stockmind-admin-baseline` contiene el estado inicial de las pantallas y las pruebas, un asset `.env` vacío y la configuración local de paquetes. Se ejecutaron allí `profile_routing_test.dart`, `base_schema_test.dart` y `development_access_test.dart` sin usar credenciales remotas. Reproduce seis fallos anteriores:

1. Perfil médico: espera el texto de empresa/sede anterior en el encabezado clínico.
2. Perfil lector: espera “Mi organización”, pero el flujo existente devuelve “Mi cuenta”.
3. Médico con varias clínicas: busca un selector que el flujo existente ya no presenta al regresar.
4. Esquema base: busca el acceso anterior del almacén sencillo.
5. Recorrido de desarrollo por almacén: espera controles anteriores de la pantalla operativa.
6. Diálogo de recepción con teclado: espera controles anteriores del almacén.

Resultado final: **87 pruebas aprobadas y los mismos 6 fallos preexistentes**, sin regresiones nuevas en la batería ejecutada. Las 19 pruebas añadidas (10 de presentación y 9 de organización autorizada/error) pasan. El análisis conserva **212 avisos informativos**, sin errores ni advertencias, igual que el análisis inicial; por esos avisos `flutter analyze --no-pub` termina con código 1. Después de quitar el acceso duplicado a Configuración, se repiten las 12 pruebas de dashboard/usabilidad y pasan todas (`mobile-tests.log`). La compilación web termina correctamente. `git diff --check` y el formato final pasan. Chromium no registra excepciones ni desbordamientos en los tamaños/temas capturados.

Los logs iniciales y finales se adjuntan para distinguirlos de las pruebas nuevas del dashboard. No se modifican pantallas operativas para resolver esos fallos ajenos al alcance.

## Límites y pendientes

Validar con una empresa y usuarios reales sigue pendiente; esta entrega no certifica RLS ni RPC remotas. Tampoco cambia sus contratos para obtener un total completo de personal o clasificar sedes históricas. Se mantienen los seis fallos de pruebas anteriores, así como los avisos informativos del analizador. No se cambian modelos, servicios, autenticación, permisos, base de datos ni dependencias. No se necesita SQL y no se crearon migraciones, commits ni despliegues.
