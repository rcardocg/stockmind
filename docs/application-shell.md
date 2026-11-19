# StockMind — Fase 1: Application Shell Web First

## Implementación

`ApplicationScaffold` integra las páginas activas conservando sus cuerpos,
AppBar, pestañas, acciones flotantes, acciones inferiores y PopScope. El shell
no añade un Navigator ni sustituye el router. Cada destino lateral llama las
rutas nombradas existentes, con sus verificaciones originales. La vuelta al
inicio clínico conserva los argumentos de especialidad de la ruta actual.

La visibilidad utiliza `OrganizationContext.medico`, `clinicaDisponible` y
`warehouse`, además del acceso DEV existente. Administrar una empresa no añade
acceso clínico. Secretaría mantiene su agenda administrativa existente y entra
desde Mi organización; no se creó una ruta alternativa hacia ella. Empresa y
sucursal se siguen seleccionando exclusivamente desde la pantalla existente.

| Ancho disponible | Distribución |
| --- | --- |
| ≥1440 px | Sidebar de 240 px, contraíble a 72 px; header y contenido acotado. |
| 1024–1439 px | Misma navegación contraíble; contenido flexible. |
| 600–1023 px | Barra lateral de iconos de 72 px con tooltips y etiquetas accesibles. |
| <600 px | Scaffold y controles móviles existentes, sin sidebar ni otro header. |

El header reutiliza el AppBar real de la página y añade el menú de tema en
anchos de tablet/escritorio. Su altura mínima es 64 px; conserva el espacio
adicional de pestañas o encabezados accesibles existentes. En escritorio muestra
empresa y sucursal seleccionadas. Los controles de cierre de sesión, retorno y
perfil DEV mantienen sus callbacks. No se añadieron notificaciones ni búsqueda.

`ApplicationShellScope` evita repetir Configuración en el header cuando ya está
en la sidebar, y evita repetir la identificación empresarial del CustomAppBar.
El contenido recibe 24 px de padding lateral en escritorio y un límite de
1440 px; se conservan los límites más estrechos de las páginas actuales.
Sidebar y páginas mantienen su propio desplazamiento. Una GlobalKey del
Scaffold conserva el estado descendiente al cambiar entre móvil y escritorio.

El estado de contracción es local a la sesión de la aplicación. Claro/Oscuro/
Sistema utiliza el controlador y la persistencia de Fase 0, sin otra clave ni
dependencia. El nuevo menú y el selector de Apariencia comparten el guardado y
la notificación de errores. Se mantienen ColorScheme, Material, radios e icono
de marca existentes; no se modificó la paleta.

## Archivos de esta fase

Componentes y tema:

- `lib/widgets/application_scaffold.dart` (nuevo).
- `lib/widgets/custom_app_bar.dart`.
- `lib/config/theme_preference.dart`.

Integración de contenedores, conservando cuerpos y lógica de las pantallas:

- `lib/screens/admin/especialidades_management_screen.dart`.
- `lib/screens/clinic/add_patient_screen.dart`.
- `lib/screens/clinic/appointments_screen.dart`.
- `lib/screens/clinic/clinic_home_screen.dart`.
- `lib/screens/clinic/consulta_form_screen.dart`.
- `lib/screens/clinic/emergency_screen.dart`.
- `lib/screens/clinic/patient_detail_screen.dart`.
- `lib/screens/clinic/patients_list_screen.dart`.
- `lib/screens/clinic/referrals_screen.dart`.
- `lib/screens/organization/organization_forms_screen.dart`.
- `lib/screens/organization/organization_screen.dart`.
- `lib/screens/organization/staff_agenda_screen.dart`.
- `lib/screens/settings/settings_screen.dart`.
- `lib/screens/warehouse/inventory_flow_screen.dart`.
- `lib/screens/warehouse/inventory_list_screen.dart`.
- `lib/screens/warehouse/inventory_qr_screen.dart`.
- `lib/screens/warehouse/qr_scanner_screen.dart`.
- `lib/screens/warehouse/register_product_screen.dart`.
- `lib/screens/warehouse/shelves_screen.dart`.
- `lib/screens/warehouse/simple_warehouse_screen.dart`.
- `lib/screens/warehouse/warehouse_home_screen.dart`.

Pruebas:

- `test/application_shell_test.dart` (nuevo).
- `test/widget_test.dart`.
- `test/consultation_template_flow_test.dart`.
- `test/clinical_premium_screens_test.dart`.
- `test/patients_list_screen_test.dart`.

Las pruebas existentes ahora distinguen el scroll de los formularios del scroll
lateral, identifican el encabezado por su contenedor y recorren el foco hasta
la tarjeta en lugar de asumir un número fijo de controles. Conservan las
comprobaciones de validación, apertura, contexto y metadatos clínicos.

Documentación y evidencia: este archivo y `docs/application-shell-validation/`.
Se conservaron los cambios anteriores sin confirmar. Esta fase no modifica
`main.dart`, rutas, proveedores de negocio, servicios, repositorios, modelos,
Supabase, SQL, dependencias ni configuración de autenticación. No hay commits.

## Validación

La suite base previa tenía **161 pruebas aprobadas y una omitida**.
Las pruebas del shell cubren los cuatro tamaños solicitados en ambos temas,
contracción/expansión, visibilidad por rol, rechazo de una navegación sin sesión,
conservación de especialidad al volver de Configuración, texto escrito y pestaña
activa al redimensionar, y el menú global de tema.

Resultados finales:

- `flutter test --no-pub --concurrency=1`: **177 pruebas aprobadas y una
  omitida**, frente a 161 aprobadas y la misma omitida antes de esta fase.
- `flutter analyze --no-pub`: **212 avisos informativos existentes**, sin
  errores ni advertencias. Comparación normalizada con el análisis base: cero
  diagnósticos nuevos.
- `flutter build web --debug --no-pub --no-web-resources-cdn`: compilación correcta.
- Formato Dart comprobado y `git diff --check` sin problemas.

Capturas reales de Chromium 156 headless sobre la compilación web de desarrollo:

- [Escritorio claro, 1440 × 900](application-shell-validation/desktop-light.png).
- [Escritorio oscuro, 1440 × 900](application-shell-validation/desktop-dark.png).
- [Sidebar contraída, 1440 × 900](application-shell-validation/desktop-collapsed-light.png).
- [Laptop, 1280 × 800](application-shell-validation/laptop-dark.png).
- [Tablet, 768 × 1024](application-shell-validation/tablet-dark.png).
- [Móvil, 390 × 844](application-shell-validation/mobile-dark.png).
- [Configuración móvil](application-shell-validation/settings-mobile-dark.png).

Se navegó con el acceso CLINIC de desarrollo existente, en un perfil temporal,
servidor local y bloqueo de solicitudes externas de la página mediante CDP.
No se iniciaron sesiones reales ni se guardaron pacientes, citas o consultas.
El cambio de tema, contracción/expansión y apertura de Configuración se probaron
con controles reales del navegador. No hubo errores JavaScript/RenderFlex
observados ni scroll horizontal del documento en las capturas; el resultado
está guardado en `application-shell-validation/browser-results.json`.

## Diferencias pendientes respecto a la referencia

No hay un mockup Clinical Premium original adjunto en el repositorio ni en esta
ejecución. Se aplicaron las medidas y estructura solicitadas, junto con la
referencia Linear ya documentada en el proyecto, conservando la identidad azul
de StockMind. No se afirma una comparación exacta con el mockup.

Las pantallas internas, métricas y formularios conservan su distribución previa.
Las capturas DEV conservan la franja de desarrollo existente y no muestran una
empresa/sucursal reales; esa identificación se verifica con contextos aislados
en pruebas. La revisión con cuentas reales y lectores de pantalla queda fuera
de esta evidencia. Esta entrega termina en el shell; no inicia el rediseño
clínico, de agenda ni de formularios.
