# StockMind Clinical Premium — avance por fases

## Auditoría y alcance

Se conservaron los cambios sin confirmar de directorio y traspasos. No se dispone de mockups adjuntos en esta ejecución. La referencia local Linear aporta jerarquía contenida y bordes sutiles; se mantiene el azul StockMind y se usa azul marino en lugar de negro. No se cambian funcionalidades para imitar esa referencia.

`lib/main.dart` contiene el MaterialApp activo; `lib/config/theme.dart` es la fuente central y `lib/core/theme/app_theme.dart` solo la reexporta. El router activo es `lib/navigation/app_router.dart`; existe también una rama heredada en core/features que no debe sustituir al flujo activo.

Los módulos auth, organización, clínico, especialidades e inventario consumen Material y AppTheme. CustomAppBar comparte encabezados; PatientCard, AppointmentCard, ConsultaCard e InventoryCard comparten registros; OrganizationFormDialog y ConsultationTemplateEditor agrupan formularios. LoadingPlaceholder, BottomNavBar y los controles core son reutilizables. TableCalendar configura estilos propios. QR/PDF requieren conservar sus colores físicos de impresión.

Muchos consumidores usan constantes claras y estilos const explícitos: no heredan por completo ColorScheme. Su adaptación pertenece a las fases siguientes. El modo oscuro de fase 2 cubre los componentes Material que heredan tema, pero todavía habrá superficies claras y colores antiguos en pantallas particulares. No se afirma una migración visual completa.

## Fase 2 implementada

- Tokens de espacio, radios, ancho de formulario y movimiento; tipografía Material existente, sin fuentes ni dependencias gráficas nuevas.
- ThemeData claro/oscuro con ColorScheme semántico, superficies, controles, diálogos, calendarios Material, listas, navegación, tablas y estados de interacción nativos.
- Selector global de tres botones Claro/Oscuro/Sistema accesible también desde autenticación. Franja de presentación separada del Navigator, oculta al abrir el teclado para conservar el espacio de formularios: conserva rutas, argumentos, callbacks y controles.
- Preferencia local con shared_preferences, ya presente transitivamente y ahora declarada directamente. Carga antes de runApp; sin intercambio con Supabase. Si falla el guardado se conserva la selección anterior y se informa al usuario.
- Movimiento de tema desactivado cuando la plataforma solicita movimiento reducido.

## Plan restante (requiere autorización)

3. Adaptar componentes existentes a colores semánticos por contexto: CustomAppBar, tarjetas de registros, controles core, estados y diálogos. Incorporar tokens de éxito/advertencia como ThemeExtension si los consumidores los necesitan; no reinterpretar estados clínicos.
4. Componer Bento responsive en módulo clínico y agenda; adaptar directorio, registro y editor de formularios conservando validación, acciones y navegación. Revisar TableCalendar y texto ampliado.
5. Extender a organización, inventario y ramas heredadas existentes. No conectar gestores de documentos fuera de rutas activas ni rediseñar QR impresos.
6. Validación visual real de escritorio/móvil, teclado, lectores de pantalla y ambos temas. No se ha realizado inspección visual de navegador en esta entrega.

## Inventario de archivos revisables

- `lib/core/routes/app_routes.dart`
- `lib/core/theme/app_theme.dart`
- `lib/core/widgets/custom_button.dart`
- `lib/core/widgets/custom_text_field.dart`
- `lib/features/auth/presentation/screens/forgot_password_screen.dart`
- `lib/features/auth/presentation/screens/login_screen.dart`
- `lib/features/auth/presentation/widgets/auth_header.dart`
- `lib/features/auth/presentation/widgets/login_form.dart`
- `lib/features/auth/services/auth_service.dart`
- `lib/features/dashboard/presentation/screens/dashboard_screen.dart`
- `lib/navigation/app_router.dart`
- `lib/navigation/navigation_guards.dart`
- `lib/navigation/route_names.dart`
- `lib/screens/admin/especialidades_management_screen.dart`
- `lib/screens/auth/login_screen.dart`
- `lib/screens/auth/signup_screen.dart`
- `lib/screens/auth/temporary_password_screen.dart`
- `lib/screens/clinic/add_patient_screen.dart`
- `lib/screens/clinic/appointments_screen.dart`
- `lib/screens/clinic/clinic_home_screen.dart`
- `lib/screens/clinic/consulta_form_screen.dart`
- `lib/screens/clinic/emergency_screen.dart`
- `lib/screens/clinic/patient_detail_screen.dart`
- `lib/screens/clinic/patients_list_screen.dart`
- `lib/screens/clinic/referrals_screen.dart`
- `lib/screens/organization/organization_forms_screen.dart`
- `lib/screens/organization/organization_management_section.dart`
- `lib/screens/organization/organization_screen.dart`
- `lib/screens/organization/staff_agenda_screen.dart`
- `lib/screens/warehouse/inventory_flow_screen.dart`
- `lib/screens/warehouse/inventory_list_screen.dart`
- `lib/screens/warehouse/inventory_qr_screen.dart`
- `lib/screens/warehouse/lots_screen.dart`
- `lib/screens/warehouse/qr_scanner_screen.dart`
- `lib/screens/warehouse/register_movement_screen.dart`
- `lib/screens/warehouse/register_product_screen.dart`
- `lib/screens/warehouse/shelves_screen.dart`
- `lib/screens/warehouse/simple_warehouse_screen.dart`
- `lib/screens/warehouse/warehouse_home_screen.dart`
- `lib/widgets/appointment_card.dart`
- `lib/widgets/bottom_nav_bar.dart`
- `lib/widgets/consulta_card.dart`
- `lib/widgets/consultation_template_editor.dart`
- `lib/widgets/custom_app_bar.dart`
- `lib/widgets/especialidad_sections.dart`
- `lib/widgets/inventory_card.dart`
- `lib/widgets/inventory_qr_dialog.dart`
- `lib/widgets/inventory_qr_reader.dart`
- `lib/widgets/loading_placeholder.dart`
- `lib/widgets/organization_form_dialog.dart`
- `lib/widgets/patient_card.dart`
- `lib/widgets/qr_configuration_dialog.dart`
- `lib/widgets/referral_agenda_section.dart`
- `lib/widgets/transfer_accept_dialog.dart`
- `lib/widgets/transfer_context_card.dart`

## Validación de esta entrega

Suite completa: 133 pruebas aprobadas y una omitida; después se añadió una prueba específica de cambio de brillo del sistema y se volvió a ejecutar el archivo de temas. Se verificaron persistencia, valor inválido, temas claros/oscuros, controles y texto al 200 % a 360 px. Las pruebas existentes cubren directorio a 320–1440 px, teclado, perfiles, inventario y traspasos. Flutter analyze: sin errores ni advertencias, 212 avisos informativos previos. No se verificó visualmente un navegador ni lectores de pantalla.

Archivos de implementación de fase 2: lib/config/theme.dart, lib/config/theme_preference.dart, lib/main.dart, pubspec.yaml y pubspec.lock. Pruebas: test/clinical_premium_theme_test.dart. El lockfile solo cambia shared_preferences de transitiva a directa, manteniendo 2.5.5. Ningún modelo, repositorio, servicio, ruta, parámetro, callback de autenticación ni SQL se modificó en esta tarea. Los cambios anteriores permanecen sin confirmar. No se hicieron commits.

## Fase 3 — Componentes compartidos

Continuación autorizada mediante «sigamos». Se reutilizan los componentes existentes y se limita el trabajo a presentación; las composiciones de pantallas/Bento quedan para fase 4.

- `lib/config/theme.dart`: `AppTheme.colors(context)` centraliza superficies, textos y colores semánticos dependientes de claro/oscuro. Los colores estáticos antiguos permanecen por compatibilidad con pantallas pendientes.
- `lib/widgets/{patient_card,appointment_card,consulta_card,inventory_card}.dart`: consumen colores contextuales y radios del sistema; heredan profundidad de CardTheme. Conservan contenido, estados y callbacks. Las acciones de citas permiten varias líneas.
- `lib/widgets/{custom_app_bar,bottom_nav_bar,loading_placeholder,especialidad_sections}.dart`: colores de encabezados, navegación, carga y texto informativo adaptados al tema.
- `lib/core/widgets/{custom_button,custom_text_field}.dart`: colores contextuales; botón con altura mínima y etiqueta flexible para texto ampliado, conservando desactivación/carga y acciones.
- Los diálogos de organización, editor de plantillas y contexto/aceptación de traspasos ya heredan estilos Material; se reutilizan sin cambios. Los colores físicos QR se conservan.
- `test/shared_premium_components_test.dart`: verifica claro/oscuro a 360 px y texto al 200 %, ausencia de desbordamientos en la cita y botón probados, y ejecución de los cuatro callbacks visibles.

No se modifican lógica clínica, autenticación, consultas Supabase, modelos, repositorios, servicios, permisos, rutas ni SQL. No hay dependencias nuevas ni commits. La validación visual real en navegador y con lector de pantalla sigue pendiente. Los colores locales de pantallas se abordarán en las fases 4–5.

Validación final de fase 3: suite completa `flutter test --no-pub --concurrency=1`, 136 pruebas aprobadas y una omitida. `flutter analyze --no-pub --no-fatal-infos`: 212 avisos informativos, sin errores ni advertencias (mismo total que fase 2). `git diff --check` sin problemas. Próxima etapa recomendada: fase 4, composición responsive de pantallas principales, previa autorización.

## Fase 4 — Pantallas principales

Continuación autorizada mediante «sigamos» tras la fase 3. Se conserva la referencia visual documentada (jerarquía, bordes y densidad de Linear, manteniendo la identidad StockMind). No hay mockups adjuntos nuevos.

- Inicio clínico: ancho máximo del sistema, acciones en paneles adaptables y métricas que reducen columnas según ancho y texto ampliado; superficies y estados claros/oscuros. Permanecen las mismas condiciones de especialidad, estadísticas, sala de espera y accesos.
- Agenda: calendario y citas del día en dos paneles cuando caben; una columna en ventanas estrechas o con texto ampliado. El calendario usa colores contextuales y filas más altas al ampliar texto. Se conservan fechas permitidas, selección, indicadores, creación, cancelación, triaje y apertura de consulta.
- Directorio: se conserva su distribución responsive previa, búsqueda y acciones; el contador hereda ahora el color de texto del tema activo. Sigue usando tarjetas, sin tabla ni navegación nueva.
- Registro: ancho de formulario limitado, pares de campos que se apilan y selectores expandidos para evitar desbordamientos. Conserva campos, controladores, validadores, guardado y contacto de emergencia.
- Formularios por especialidad: ancho acotado; editor con acción de edición etiquetada, controles de reordenamiento que pueden envolver y jerarquía de vista previa. Publicación, versiones, selección, eliminación y protección de cambios sin guardar conservan sus callbacks.

Archivos de pantalla: `lib/screens/clinic/{clinic_home_screen,appointments_screen,patients_list_screen,add_patient_screen}.dart`, `lib/screens/organization/organization_forms_screen.dart` y `lib/widgets/consultation_template_editor.dart`.

Se añaden únicamente dos composiciones en `lib/widgets/clinical_layout.dart`: `ClinicalContent` limita ancho sin añadir scroll; `AdaptiveClinicalPanels` distribuye hijos con altura natural y conserva su orden. No existían componentes reutilizables equivalentes. Se usan en inicio, agenda y formularios para evitar repetir reglas de ancho y texto ampliado. No hay dependencias nuevas.

Pruebas nuevas: `test/clinical_premium_screens_test.dart`, inicio/agenda/registro a 320, 800 y 1440 px en claro/oscuro; texto al 200 % en tamaños estrechos, comprobación de distribución de agenda y validadores requeridos mientras sus campos están construidos.

Hallazgo fuera del alcance visual: el registro ya usaba un `ListView` con construcción diferida. La prueba inicial al desplazarse hasta Guardar observó que los validadores requeridos fuera de vista podían dejar de participar en `Form.validate()`. Se conserva esa implementación por la prohibición de cambiar validaciones/lógica; requiere revisión funcional separada. No se certifica el envío de formularios vacíos como parte de esta fase.

No se modifican modelos, repositorios, servicios, permisos, consultas Supabase, rutas, parámetros, autenticación ni SQL. Se preservan cambios anteriores sin confirmar. No hay commits. Queda pendiente revisión visual real en navegador, móvil y lector de pantalla. Esta entrega se detiene antes de fase 5 (resto de la aplicación).

Validación final de fase 4: suite completa `flutter test --no-pub --concurrency=1`, **142 pruebas aprobadas y una omitida**, incluidas las seis combinaciones nuevas y la posición de los paneles de agenda. `flutter analyze --no-pub --no-fatal-infos`: **212 avisos informativos, sin errores ni advertencias**, igual que la fase anterior. `git diff --check` sin problemas. Próxima fase visual recomendada: fase 5, únicamente después de revisar esta entrega; revisar el hallazgo funcional de validación como tarea separada.

## Fase 5 — Extensión a los módulos restantes

Continuación autorizada mediante «sigamos» después de la fase 4. Se aplican únicamente estilos y composiciones de presentación. Se reutilizan AppTheme, Material, ClinicalContent y AdaptiveClinicalPanels; no se crean componentes de datos, dependencias ni rutas.

### Cambios

- Autenticación activa: fondo degradado contextual, tarjeta y mensajes claros/oscuros, espaciado compacto en ventanas estrechas. Cambio de contraseña temporal con desplazamiento para texto ampliado/teclado. Registro y recuperación conservan los mismos callbacks y destinos. La configuración de autenticación de la APK continúa diferida.
- Organización y agenda administrativa: textos e iconos adaptados al tema. Gestión de sedes/personal y formularios ya heredaban los controles Material; sus condiciones y acciones se conservan.
- Inventario: resumen con columnas que responden al texto ampliado; catálogo, estanterías, almacén y operaciones con ancho acotado. Registro de producto usa el ancho de formulario del sistema. Mensajes, encabezados y estilos QR en pantalla siguen el tema. Las etiquetas QR y sus colores físicos de impresión no cambian.
- Clínico restante: expediente, consulta, emergencia y buzón con colores contextuales. Consulta/emergencia y expediente usan límites de ancho existentes; filas de campos adaptables y selectores expandidos. Pestañas del expediente desplazables para preservar las etiquetas con texto ampliado. Se conservan triaje, valores, validadores, condiciones, estados, historial y vínculos.
- Rama heredada `features`: adaptación de estilos y distribución de sus pantallas existentes sin conectarla a rutas activas. Los datos y callbacks de demostración que ya existían en esa rama no se amplían ni se introducen en flujos reales. El gestor de documentos fuera de rutas activas no se conecta ni se construye.
- AppTheme incorpora roles de tipografía contextual y degradado de autenticación. Los tamaños de texto heredados se conservan, con colores del tema activo. Se mantienen las constantes anteriores para compatibilidad.

### Archivos de esta fase

- `lib/config/theme.dart`.
- `lib/screens/auth/{login_screen,temporary_password_screen}.dart`.
- `lib/screens/organization/{organization_screen,staff_agenda_screen}.dart`.
- `lib/screens/admin/especialidades_management_screen.dart`.
- `lib/screens/clinic/{patient_detail_screen,consulta_form_screen,emergency_screen,referrals_screen}.dart`.
- `lib/screens/warehouse/{warehouse_home_screen,inventory_list_screen,inventory_flow_screen,simple_warehouse_screen,register_product_screen,shelves_screen,inventory_qr_screen,qr_scanner_screen}.dart`.
- `lib/features/auth/presentation/screens/{login_screen,forgot_password_screen}.dart` y `widgets/{auth_header,login_form}.dart`.
- `lib/features/dashboard/presentation/screens/dashboard_screen.dart`.
- `lib/widgets/inventory_qr_dialog.dart`.
- `test/clinical_premium_remaining_test.dart`: seis combinaciones de 320/800/1440 px y claro/oscuro, texto al 200 % en tamaños estrechos; autenticación, contraseña temporal, organización, almacén, emergencia, expediente y edición, y tres pantallas heredadas. Transporte de red aislado: estas comprobaciones no envían solicitudes remotas.
- `test/widget_test.dart`: la comprobación visual del fondo de login ahora espera el degradado del tema activo; conserva las comprobaciones de marca, alternancia de registro y visibilidad de contraseña.

Las pruebas iniciales detectaron y permitieron corregir una importación faltante y desbordamientos en los selectores del expediente, el enlace de retorno heredado y el título del dashboard heredado. No se modifican contratos de autenticación ni llamadas Supabase para corregirlos.

No se modificaron modelos, repositorios, servicios, proveedores, rutas, permisos, persistencia ni SQL durante esta fase. Se conservan todos los cambios previos sin confirmar. No hay commits. El hallazgo funcional del registro documentado en fase 4 sigue pendiente de revisión separada. No se realizó inspección visual de un navegador/dispositivo real ni con lector de pantalla; esa verificación corresponde a fase 6.

Validación final de fase 5: `flutter test --no-pub --concurrency=1`, **148 pruebas aprobadas y una omitida**. `flutter analyze --no-pub --no-fatal-infos`: **212 avisos informativos, sin errores ni advertencias**, mismo total previo. `git diff --check` sin problemas. Las seis pruebas nuevas cubren nueve pantallas y la edición del expediente; no equivalen a una inspección visual real ni certifican accesibilidad con lector de pantalla. Próxima etapa: fase 6 de validación, tras revisar esta entrega.

## Fase 6 — Validación y correcciones de accesibilidad

Continuación autorizada mediante «sigamos» tras fase 5. Revisión de Git y AGENTS.md realizada; se conservan los cambios anteriores sin confirmar.

### Hallazgos corregidos

1. En Chromium, el selector global se veía pero no aparecía en el árbol accesible: el bloqueo semántico de la ruta descartaba los nodos anteriores del mismo contenedor. `lib/main.dart` delimita el Navigator con un contenedor semántico, conservando rutas, jerarquía visual y callbacks. El selector vuelve a aparecer junto a los campos de la ruta. También adapta al tema los colores del banner DEV existente.
2. El texto del selector seleccionado en claro tenía contraste 3,99:1. `lib/config/theme_preference.dart` utiliza `onPrimaryContainer` sobre `primaryContainer`; `lib/config/theme.dart` reutiliza el azul suave StockMind para el contenedor claro, mejorando también las etiquetas con texto azul. El azul principal se conserva.

No se modificó autenticación, permisos, modelos, repositorios, servicios, lógica clínica, Supabase ni SQL. No hay dependencias nuevas, commits ni cambios de rutas.

### Comprobaciones automatizadas

- `test/clinical_premium_accessibility_test.dart`: contraste mínimo 4,5:1 de texto sobre superficies, estados, etiquetas, botones primarios/de peligro y selección del tema en claro/oscuro; contraste mínimo 3:1 para borde de campo/foco y borde de foco de al menos 2 px. Teclado Tab, Shift+Tab y Enter en el selector, con etiquetas semánticas.
- `test/widget_test.dart`: prueba nueva del árbol accesible de la aplicación real, incluyendo Claro/Oscuro/Sistema y los campos de autenticación.
- Suite completa: **152 pruebas aprobadas y una omitida**, `flutter test --no-pub --concurrency=1`.
- `flutter analyze --no-pub --no-fatal-infos`: **212 avisos informativos previos, sin errores ni advertencias**.
- `git diff --check`: sin problemas.
- `flutter build web --debug --no-pub --no-web-resources-cdn`: compilación correcta. Se revisó esta compilación de desarrollo; no se desplegó ni se certificó un build de producción.
- Las pruebas anteriores mantienen cobertura de 320/800/1440 px, texto al 200 %, búsqueda, apertura por teclado, validadores construidos, formularios versionados y contratos existentes con transporte aislado. Una prueba omitida no se considera validada.

### Inspección real en Chromium

Chromium 156 en modo headless, perfil temporal nuevo, servidor exclusivamente local y solicitudes externas bloqueadas mediante CDP. Se navegó únicamente con los accesos de desarrollo que ya existían; no se inició una sesión real, enviaron formularios ni ejecutaron operaciones clínicas/de inventario. No se añadieron datos para la revisión.

Se inspeccionaron capturas a **1440 × 1000** y **390 × 844**: login, inicio clínico, agenda, directorio vacío, registro, resumen de almacén y panel administrativo DEV. Se comprobó el cambio claro/oscuro, persistencia de oscuro tras recargar y presencia del selector en el árbol accesible del navegador. No se observaron desbordamientos en esas capturas ni excepciones JavaScript en la navegación inspeccionada. Los formularios largos conservan desplazamiento vertical; una captura no representa todo su contenido.

Capturas de evidencia:

- [Login oscuro, ventana estrecha](clinical-premium-validation/login-mobile-dark.png).
- [Inicio clínico oscuro, escritorio](clinical-premium-validation/clinic-desktop-dark.png).
- [Agenda oscura, escritorio](clinical-premium-validation/agenda-desktop-dark.png) y [ventana estrecha](clinical-premium-validation/agenda-mobile-dark.png).
- [Directorio claro, ventana estrecha](clinical-premium-validation/directory-mobile-light.png).
- [Registro claro, ventana estrecha](clinical-premium-validation/registration-mobile-light.png).
- [Resumen de almacén claro, escritorio](clinical-premium-validation/warehouse-desktop-light.png).
- [Administración DEV oscura, ventana estrecha](clinical-premium-validation/organization-mobile-dark.png).

### Límites y pendientes

- No se probó NVDA, VoiceOver, TalkBack ni un dispositivo físico. El árbol semántico y las pruebas no certifican por sí solos toda la accesibilidad.
- Texto al 200 % comprobado en pruebas Flutter; en Chromium se revisaron tamaños de ventana, sin certificar zoom nativo del navegador al 200 % ni un teclado virtual físico.
- Se requieren cuentas autorizadas para revisar visualmente datos reales, estados de error remotos, formularios por especialidad con contenido y traspasos de extremo a extremo. Esta revisión aislada no certifica la instalación SQL remota.
- La agenda conserva los nombres de mes/días en inglés que ya usaba TableCalendar. Su localización global queda pendiente de una revisión específica; no se cambian locale ni formatos funcionales en esta fase.
- Sigue pendiente el hallazgo de fase 4 sobre validadores del registro fuera de vista. Es una tarea funcional separada; no se corrigió ni se certificó el envío de un registro vacío.
- La autenticación de APK y el gestor de documentos no conectado continúan diferidos.

Con esto termina la implementación y la validación local del Design System. La aceptación final requiere la revisión manual restante indicada arriba; no se afirma una certificación completa en producción.
