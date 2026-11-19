# Reorganización de la navegación clínica

Implementación del mapa aprobado, sin cambios de negocio, Supabase, modelos,
servicios, repositorios, validación ni persistencia clínica.

## Destinos y permisos

| Destino | Pantalla reutilizada | Ruta |
| --- | --- | --- |
| Inicio | ClinicHomeScreen | `/clinic/home` |
| Agenda | AppointmentsScreen | `/clinic/appointments` |
| Pacientes | PatientsListScreen | `/clinic/patients` |
| Traspasos | ReferralsScreen | `/clinic/transfers` (nuevo acceso nombrado) |
| Apariencia | SettingsScreen y ThemeModeSelector | `/settings` |
| Formularios de mis especialidades | OrganizationFormsScreen | `/clinic/forms` (nuevo acceso nombrado) |
| Administración de empresa | OrganizationScreen | `/admin/dashboard` |

Las rutas clínicas conservan la comprobación del router: sesión, contexto,
cambio de contraseña pendiente, médico y clínica disponible. Los dos accesos
nuevos pasan por esa misma comprobación. Formularios mantiene el filtrado y las
autorizaciones del servidor; no se habilita en DEV. El buzón mantiene sus
comandos y transiciones actuales. Administración utiliza la ruta administrativa
existente y su comprobación de administrador; no se crean operaciones nuevas.

Configuración sigue siendo una pantalla global. Sus enlaces dependen del
contexto autorizado y llevan a rutas protegidas; una pantalla pública de
preferencias no concede acceso clínico ni administrativo. Personal, clínicas,
sucursales, especialidades y configuración empresarial se administran desde el
panel existente. Empresa y sucursal permanecen ocultas a no administradores.

## Composición

`ClinicalSection` define una sola vez el orden, etiquetas, iconos y rutas:
**Inicio → Agenda → Pacientes → Traspasos**. La sidebar y la NavigationBar móvil
consumen esa definición y comparten el callback de navegación. La sección activa
se conserva también en registro, expediente y detalle de traspasos.

El shell transporta la especialidad al navegar. Las pantallas principales que
reciben especialidad mediante constructor la entregan explícitamente al shell.
Configuración conserva los argumentos cuando se abre desde el encabezado.

Inicio conserva métricas, espera, citas de hoy y callbacks de atención. Se
retiran de allí los enlaces de gestión de formularios, buzón, directorio y alta;
se accede a ellos desde sus secciones. Registrar paciente sigue en Pacientes;
los expedientes y las citas mantienen los accesos a consulta. Ingreso de
emergencia conserva su callback y se presenta como acción destacada. Agenda
mantiene la restricción existente de no crear citas en especialidad Emergencia.

No se rediseñan las tarjetas, calendarios ni formularios. Se conservan el header,
los controles contextuales y los botones inferiores del expediente; en móvil
estos últimos se sitúan sobre la navegación clínica.

## Archivos de esta entrega

- `lib/navigation/clinical_navigation.dart` (nuevo).
- `lib/navigation/route_names.dart`.
- `lib/navigation/app_router.dart`.
- `lib/widgets/application_scaffold.dart`.
- `lib/widgets/custom_app_bar.dart`.
- `lib/screens/clinic/clinic_home_screen.dart`.
- `lib/screens/clinic/appointments_screen.dart`.
- `lib/screens/clinic/patients_list_screen.dart`.
- `lib/screens/clinic/add_patient_screen.dart`.
- `lib/screens/clinic/patient_detail_screen.dart`.
- `lib/screens/clinic/referrals_screen.dart`.
- `lib/screens/settings/settings_screen.dart`.
- `lib/screens/organization/organization_forms_screen.dart`.
- `test/application_shell_test.dart`.
- `docs/clinical-navigation.md` (nuevo).

## Verificación y dependencias

La suite base de esta ejecución tenía 166 pruebas aprobadas, 11 fallos y una
omitida. Los fallos previos están en `widget_test.dart`,
`profile_routing_test.dart` y `patients_list_screen_test.dart`; incluyen
expectativas anteriores de visibilidad empresarial y selección de contexto.
No se modifica autenticación ni selección de empresa para resolverlos en esta
fase de navegación.

Las pruebas focalizadas de shell y Configuración pasan: 29 pruebas. Cubren cuatro
tamaños en ambos temas, navegación real en escritorio y móvil, argumentos de
especialidad, alta dentro de Pacientes, visibilidad de Configuración, rechazo de
acceso con contexto obsoleto sin sesión, y Agenda de Emergencia sin alta de citas.

Verificación final:

- `flutter test --no-pub --concurrency=1`: 170 aprobadas, 11 fallos previos y una
  omitida. La comparación de los nombres de los casos fallidos contra la línea
  base no encontró fallos nuevos; no se presenta la suite completa como aprobada.
- `flutter analyze --no-pub`: 212 avisos informativos previos, sin errores ni
  advertencias. Comparación normalizada contra el análisis base: cero
  diagnósticos nuevos.
- `flutter build web --debug --no-pub --no-web-resources-cdn`: compilación correcta.
- Formato Dart aplicado y `git diff --check` sin problemas.

Queda pendiente resolver los 11 casos previos en una revisión de la restricción
de visibilidad empresarial y selección de contexto. Las dependencias de SQL y
despliegue remoto ya señaladas en `organization-care.md` no se consideran
resueltas por reorganizar la interfaz. No se añadieron dependencias, migraciones
ni commits.
