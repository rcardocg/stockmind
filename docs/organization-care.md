# Organización y atención de pacientes

Implementación local: Flutter + funciones PostgreSQL transaccionales + RLS. No se ejecutaron cambios sobre Supabase remoto ni se asignó `test@mail.com` a una empresa. No se duplicaron Sanatorio Hutatlan ni Hospital rusbel. No se incorporaron cobros ni dependencias Flutter.

## Revisión y despliegue (referencia histórica)

El backend actual utiliza las tablas existentes y SQL manual. Las migraciones
mencionadas en esta sección describen una implementación anterior: no ejecutarlas
para instalar la fase 3. La configuración vigente fue confirmada mediante las
definiciones SQL proporcionadas por el usuario.

Se revisaron `db.md`, el esquema facilitado, los servicios/pantallas/proveedores y `20261011_inventory_flow.sql`, incluyendo triggers, funciones y políticas. La autenticación dependía de `profiles`, había accesos de desarrollo, los servicios clínicos no enviaban contexto y el inventario autorizaba mediante roles globales de `app_metadata`. La auditoría clínica se escribía desde Flutter. El esquema facilitado no contiene las definiciones de las políticas/triggers del proyecto remoto y presenta FKs compuestas como referencias separadas y un DEFAULT empresarial que PostgreSQL no admite literalmente. No se asumió que ese texto fuera ejecutable.

1. Ejecutar **solo lectura** `database/operations/organization_preflight.sql` en el proyecto real y conservar su salida. Confirmar las definiciones reales del consecutivo/código, las FKs, políticas y triggers. Revisar también cualquier RPC privilegiada anterior y cualquier trigger de Auth que asigne membresías. La migración se detiene ante RPCs `SECURITY DEFINER` expuestas no revisadas sobre tablas protegidas, o un trigger directo de Auth que asigne membresías. Este control no reemplaza la revisión de funciones que deleguen indirectamente.
2. Respaldar el proyecto. Si el flujo de inventario del repositorio todavía no está aplicado, aplicar primero `database/migrations/20261011_inventory_flow.sql` (una vez). No repetir migraciones ya aplicadas.
3. Aplicar `database/migrations/20261015_organization_care.sql` **una vez**, con el rol propietario de las tablas/funciones y permiso para crear el rol sin login `stockmind_inventory_executor`. Es una transacción; no realiza backfill ni elimina filas. Sustituye las políticas de las tablas afectadas para eliminar permisos permisivos anteriores. Si el proveedor restringe `CREATE ROLE`/cambio de propietario, el DBA debe provisionar este rol antes; no sustituirlo por un rol con BYPASSRLS.
4. Desplegar la aplicación junto con la migración: la RPC de inventario ahora requiere empresa y sede. El motor existente se conserva, ejecutado por un rol que obedece RLS, y se resuelve explícitamente su ambigüedad preexistente entre variables PL/pgSQL y alias SQL.
5. Desplegar `supabase/functions/send-staff-invitation` con verificación JWT habilitada. Configurar **solo en secretos del servidor** `RESEND_API_KEY`, `INVITATION_FROM` (remitente verificado) y `APP_URL` (URL pública del cliente). La función usa la sesión del solicitante, comprueba su administración y envía la invitación persistida por la BD. No necesita service-role. Si falla el envío, la invitación permanece disponible en la cuenta destinataria; el administrador puede reenviarla desde la pantalla. Los correos de registro/recuperación los envía Supabase Auth mediante su SMTP configurado.
6. Habilitar confirmación de correo y configurar Site URL/Redirect URLs de Supabase Auth. Android/iOS tienen callback `stockmind://auth-callback`; compilar móvil con `--dart-define=AUTH_REDIRECT_URL=stockmind://auth-callback`. En web usar la URL HTTPS permitida; sin ese parámetro se usa Site URL. Validar entrega SMTP, apertura real de enlaces y callback en dispositivos de destino. Las pruebas locales usan transporte Auth simulado; no prueban entrega de correos ni configuración del proyecto remoto.

El envío conserva una clave de idempotencia por invitación para reintentar sin duplicar el mensaje: [documentación de Resend](https://resend.com/changelog/idempotency-keys).

Referencia aplicada: [funciones de base de datos](https://supabase.com/docs/guides/database/functions), [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), [eventos Auth de Flutter](https://supabase.com/docs/reference/dart/auth-onauthstatechange).

## Uso

### Panel administrativo unificado (fase 1)

La selección de organización y la administración comparten `OrganizationScreen`.
Al elegir una empresa administrada, el panel permite registrar clínicas, bodegas
y personal directamente, sin abrir otro menú de preparación. Crear una sede
actualiza las sucursales disponibles y conserva la selección actual.

Los registros de clínicas y bodegas comparten el formulario de sede y la operación
existente `preparar_sede`; las sucursales de empresas no sanitarias conservan
`crear_sucursal`. El personal conserva `provision-staff`, la selección de clínica,
especialidades y plantillas. Las invitaciones siguen disponibles como alternativa
para incorporar cuentas existentes.

Las rutas anteriores `/admin/dashboard`, `/admin/users` y `/admin/clinics` llevan
al mismo panel y requieren administración de empresa. El acceso ADMIN de desarrollo
muestra ese panel con los registros deshabilitados y permite abrir los módulos de
demostración sin consultar Supabase. Se retiraron las pantallas administrativas
vacías y se compartió el diálogo de datos de organización.

Esta fase no requiere SQL ni cambios de tablas.

### Dueño que también atiende (fase 2)

El panel incorpora **Atender como médico** para asignar la cuenta actual a una
clínica y sus especialidades, reutilizando la selección de clínica, especialidades
y plantillas del registro de personal. No solicita correo ni contraseña ni crea
un usuario nuevo. La RPC existente `asignar_personal_directo` recibe al usuario
autenticado, conserva `administrador` en la empresa y asigna `medico` en la clínica.
El rol de sede anterior se reemplaza en esa clínica; las demás sedes se conservan.

Al completar la asignación se recargan las membresías y se selecciona la clínica
configurada. El perfil muestra **Administrador de empresa · Doctor** y permite
abrir **Mis pacientes y consultas**, manteniendo el panel administrativo. Ser
administrador sin esta asignación continúa sin habilitar las rutas clínicas.

El motivo de esta separación es permitir que el dueño atienda con su identidad
actual sin convertir la administración de empresa en acceso general a expedientes.
Las consultas y pacientes conservan los filtros de empresa, clínica y médico y
las autorizaciones existentes del servidor.

No se requiere SQL adicional si las RPC del registro de personal ya están
instaladas. La validación usa HTTP simulado y PostgreSQL temporal local; no
comprueba el despliegue remoto ni sustituye una prueba manual en la APK.

### Control de fases

| Fase | Estado | Motivo / resultado |
| --- | --- | --- |
| 1. Administración única | Implementada | Un único panel y formularios compartidos para clínicas, bodegas y personal. |
| 2. Dueño que también atiende | Implementada | Administración y atención médica con la misma cuenta y permisos separados. |
| 3. Formularios configurables | En curso | Implementación local y SQL probados; pendiente ejecutar SQL manual y validar el circuito remoto. |
| 4. Referencias con agenda | En curso | Consulta de ocupación y referencia sin confirmar implementadas localmente; SQL y validación remota pendientes. |
| 5. Buzón y aceptación de traspasos | En curso | Flujo completo implementado y probado localmente contra las políticas y triggers suministrados. SQL actualizado pendiente de ejecución manual y validación remota. |

La redirección de autenticación de la APK permanece diferida por decisión del
usuario. La fase 2 está aprobada; el bloque actual autorizado es la fase 5, con aceptación de referencias y expediente compartido.

### Avance de fase 3 (2026-10-29)

El panel administrativo abre **Formularios por especialidad**, reutilizando el
selector de clínica del registro de personal. Dentro se seleccionan especialidad
y plantilla mediante dropdown. El editor permite agregar, editar, quitar,
ordenar y marcar campos obligatorios, con vista previa del renderizador existente.
Cambiar de plantilla o salir pide descartar explícitamente los cambios pendientes;
los errores de publicación conservan el borrador. Los accesos de desarrollo no
hacen solicitudes de configuración.

Las definiciones instaladas facilitadas por el usuario confirman que
`sucursales.plantillas_consulta` contiene un mapa especialidad → UUID, y que el
catálogo y las definiciones generales se construían dentro de las RPC. La API no
expone las tablas de las migraciones antiguas; la implementación actual usa las
funciones proporcionadas, sin depender de ellas.

SQL entregado directamente en la conversación, pendiente de ejecución manual:

- Añade **solo una columna JSONB** `sucursales.formularios_versiones`, sin tablas
  nuevas. El mapa `plantillas_consulta` mantiene su formato y sus asignaciones.
- Cada publicación añade un UUID inmutable con definición, versión, especialidad,
  plantilla de partida, actor y fecha. Cambia el puntero vigente de esa
  especialidad únicamente en esa clínica. La ampliación por hospital descrita
  abajo comparte la biblioteca de versiones entre sus clínicas; cada clínica
  conserva su selección vigente. No se modifica el catálogo global de especialidades.
- El catálogo conserva general, ginecología y emergencia y añade bases
  **provisionales** de pediatría, medicina interna y traumatología. La especialidad
  correspondiente debe existir en el catálogo; no se crean especialidades.
- La ampliación por hospital autoriza a administradores y médicos según su
  especialidad; el médico consulta y gestiona exclusivamente sus especialidades
  autorizadas. Las funciones auxiliares
  no se exponen a los roles de la API; un trigger bloquea la escritura directa de
  la configuración por `authenticated`/`anon`. Se conservan las políticas RLS y
  los controles de identidad clínica instalados.
- La publicación bloquea la fila de la clínica y comprueba el UUID vigente que
  leyó el editor. Una publicación concurrente obliga a recargar. El guardado
  clínico bloquea la misma fila, comprueba UUID y versión y toma el snapshot del
  servidor. Una cita incompatible revierte toda la operación, como antes.
- Las ediciones validan las respuestas contra el snapshot histórico. UUID,
  versión, snapshot y especialidad no pueden cambiar en una consulta existente.
  El SQL no actualiza filas históricas. El registro clínico y los snapshots se
  mantienen en las columnas existentes de `consultas`.

Cambios adicionales de Flutter: el médico siempre usa `plantilla_clinica`, envía
UUID y versión al guardar y bloquea el guardado si el formulario no pudo cargarse.
Puede reintentar la carga. Una plantilla vacía no restaura campos ginecológicos
eliminados. Las consultas antiguas sin snapshot no cargan la plantilla vigente y
conservan sus datos adicionales. Las tarjetas del historial usan las etiquetas y
el orden del snapshot guardado. Los campos booleanos distinguen una respuesta
pendiente de una respuesta «No». El registro de personal conserva por defecto la
plantilla publicada de cada especialidad.

Validación local:

- 45 pruebas Flutter aprobadas entre editor, pantalla administrativa, consultas
  nuevas/históricas, visualización del historial, carga fallida, perfiles, registro
  de personal y accesos de desarrollo.
  Los avisos de hit-test de una prueba de desarrollo existente no causaron fallos.
- `flutter analyze --no-pub --no-fatal-infos`: sin errores ni advertencias;
  conserva avisos informativos del proyecto.
- `python3 database/tests/run_form_template_tests.py /ruta/al/sql-entregado.sql`
  contra PostgreSQL temporal en `/tmp:55443`, usuario `stockmind`. Reproduce las
  funciones de membresía suministradas y las columnas JSONB ya instaladas; usa
  una autorización de pacientes simplificada y políticas de prueba para aislar
  el cambio. Verifica seis bases, publicación administrativa, aislamiento,
  definiciones inválidas, tipos y obligatoriedad de respuestas, snapshots
  históricos, rollback de cita, concurrencia y reinstalación conservando datos.
  No prueba las políticas remotas ni sustituye las pruebas integrales de perfiles.
- No se ejecutó SQL remoto ni se crearon tablas o archivos de migración de
  producción. El SQL de prueba queda fuera del repositorio; el script de pruebas
  recibe su ruta como argumento.

Limitaciones y pendientes para cerrar la fase: ejecutar el SQL manual y desplegar
el cliente conjuntamente, comprobar en Supabase/APK una publicación administrativa,
una consulta nueva con esa versión y una consulta histórica con su formulario y
datos anteriores; comprobar también rechazo a una cuenta de otra empresa. La
fase sigue **en curso** hasta esa validación. Las plantillas provisionales deben
ser revisadas por el equipo antes de usarlas. La fase 4 está autorizada y en curso; la
autenticación móvil permanece diferida.

### Gestión de versiones por hospital y especialidad

El SQL complementario se entrega en la conversación para ejecutarse después del
SQL anterior de fase 3. Reutiliza `formularios_versiones` y `plantillas_consulta`;
no añade columnas ni tablas. No se aplicó SQL remoto.

- Las bases globales v1 se conservan y no se renombran. `sm_base_especialidad`
  selecciona la base correspondiente a la especialidad del catálogo existente.
- Las versiones v2+ forman una biblioteca del hospital (`empresa_id`), reuniendo
  las versiones ya guardadas en sus sucursales. Una sede inactiva no hace perder
  sus versiones. La numeración de revisiones es por hospital y especialidad.
- El administrador gestiona todas las especialidades del hospital. Un médico
  necesita membresía activa de médico en la clínica y la especialidad asignada;
  secretaría, inventario, médicos de otra especialidad/hospital y membresías
  suspendidas no pueden gestionarlas. El catálogo no devuelve archivos completos
  de otras especialidades en el objeto de sucursal.
- `catalogo_formularios` filtra especialidades y versiones en servidor. La pantalla
  filtra también por la especialidad seleccionada. El acceso del médico está en
  **Formularios de mis especialidades** dentro del módulo clínico y se oculta en
  desarrollo. El panel administrativo conserva su acceso existente.
- **Renombrar versión del hospital** cambia únicamente el nombre y registra actor
  y fecha; conserva UUID, número y definición. Solo está disponible para v2+ y
  comprueba el nombre anterior para rechazar sobrescrituras concurrentes.
  El cambio se refleja en todas las copias de esa versión dentro del hospital.
- Editar campos publica la siguiente revisión; conserva las versiones anteriores
  y sus snapshots clínicos. **Usar esta versión en la clínica** permite activar
  una revisión existente de la biblioteca sin generar otra. No se permite activar
  un borrador con campos modificados sin publicarlo primero.
- Publicar, activar y renombrar bloquean la fila de la empresa para coordinar
  operaciones entre clínicas. La activación conserva una copia de la definición
  en la clínica para reutilizar el guardado clínico y la validación de snapshots
  ya instalados. Las consultas históricas no cambian.

Verificación adicional: 47 pruebas Flutter aprobadas (40 se repitieron tras
añadir el acceso en el módulo clínico); análisis sin errores ni advertencias, con
212 avisos informativos existentes. Pruebas SQL locales de filtros y rechazo por especialidad,
cruces de hospital, renombrado válido/inválido y concurrente, protección de bases,
activación compartida, numeración entre sedes, preservación histórica y
reinstalación. Ejecutar con:
`python3 database/tests/run_form_template_tests.py SQL_FASE3 SQL_HOSPITAL`.
El fixture sigue siendo local y no prueba las políticas remotas. Se mantienen
pendientes la ejecución manual del SQL y la validación en Supabase/APK para
cerrar la fase 3.

### Fase 4 — Referencias con consulta de agenda (2026-10-30)

El esquema real facilitado por el usuario contiene fecha y hora de inicio en
`citas`, sin duración, jornada, turnos ni tablas de red autorizada. La columna
`sucursales.departamento` corresponde a la dirección geográfica y no se presenta
como un departamento clínico. La selección receptora utiliza clínica/área y
especialidad dentro de la empresa actual; no se habilitan referencias externas.

Cambios:

- Al elegir **Derivación** en una atención nueva, se seleccionan clínica,
  especialidad y médico receptor. La lista de receptores incluye otras
  especialidades del hospital, independientemente de las especialidades que
  puede gestionar el médico en los formularios de fase 3.
- Se reutilizan `AppointmentRepository`, `SupabaseService`, `citas`, las membresías
  de sede y `especialidades`. `directorio_referencias` y `ocupacion_receptor`
  añaden consultas con permisos mínimos: el doctor de origen no puede usar la
  agenda administrativa existente, que incluye datos de pacientes y requiere
  otros roles. La nueva respuesta solo contiene horas de inicio y estados.
- La ocupación del receptor contempla sus citas activas del día en todas las
  clínicas del hospital, sin incluir otras empresas. Citas canceladas o atendidas
  no se consideran activas. No se devuelven identidades, motivos ni expedientes
  de otros pacientes. Una lectura fallida bloquea el guardado; no se interpreta
  como una agenda vacía. Cambiar receptor/fecha invalida la lectura y se ignoran
  respuestas tardías de una selección anterior.
- Siempre se muestra **Disponibilidad sin confirmar**, incluso con cero citas.
  No se generan horas libres, jornadas ni duraciones. Se puede proponer una
  fecha y una hora opcional; una hora de inicio ya ocupada bloquea la propuesta.
- SQL manual pendiente: añade únicamente `consultas.referencia_destino` JSONB,
  sin tablas nuevas. El trigger guarda el receptor validado, nombres del
  catálogo, motivo, fecha/hora propuesta y marca de lectura del servidor.
  Fuerza `disponibilidad=sin_confirmar` y `reserva_cita=false`, ignorando etiquetas
  que pudiera enviar el cliente. La referencia se guarda en la misma operación
  que la consulta; no crea citas ni cambia la asignación del paciente.
- La referencia guardada es histórica e inmutable; las consultas anteriores sin
  referencia permanecen sin ella. El editor conserva la referencia original y
  la tarjeta clínica muestra su destino, motivo y condición sin confirmar.
- Un trigger de `citas` valida coincidencias de inicio en inserts,
  reprogramaciones y reactivaciones, cubriendo tanto el médico como secretaría.
  Usa bloqueo transaccional por empresa/médico/día y compara todas las clínicas
  del hospital. Las referencias vuelven a leer la ocupación en servidor al
  guardarse usando el mismo bloqueo. No se eliminan duplicados históricos y los
  cambios de estado de citas activas existentes siguen permitidos.
- En desarrollo no se consulta el directorio remoto ni se simula una referencia
  persistida. Se conservaron los cambios de las fases anteriores y no se tocó
  la autenticación móvil diferida.

Limitaciones explícitas: sin duración no se puede comprobar el solapamiento de
intervalos distintos ni afirmar cuándo termina una cita; sin jornada no se puede
confirmar que un médico trabaja en una fecha/hora. Tampoco se comprueba la agenda
en otras empresas. El bloqueo por inicio no representa una disponibilidad
completa y una propuesta no bloquea una hora para futuras citas. No se incorpora
buzón, aceptación, cambio de responsable ni transferencia de contexto: fase 5.

Validación local: 45 pruebas Flutter aprobadas de selección receptora, agenda vacía, errores,
respuestas tardías, propuesta ocupada, serialización/historial y guardado desde
el formulario, junto con perfiles, personal y desarrollo. El análisis termina sin
errores ni advertencias y conserva avisos informativos del proyecto. Pruebas PostgreSQL con
los helpers suministrados y la RPC real de fase 3:
`python3 database/tests/run_referral_tests.py SQL_FASE4 SQL_FASE3`.
Comprueban permisos, aislamiento, datos mínimos de agenda, guardado transaccional,
referencia inmutable, reservas concurrentes entre clínicas, reprogramación,
reactivación y rechazo de una hora ocupada entre lectura y guardado. Usan una
base temporal y políticas RLS de fixture, sin conexión al proyecto remoto.

Estado: **en curso**. Pendiente ejecutar el SQL manual completo como propietario,
desplegar el cliente actualizado y comprobar en Supabase/APK una referencia
nueva, un receptor revocado, la preservación de consultas históricas y una
colisión de reservas desde dos sesiones. El avance local de fase 5 se describe abajo.

### Fase 5 — Buzón y aceptación de traspasos

El diagnóstico proporcionado por el usuario identifica la causa del fallo del
instalador anterior: `audit_logs` existe pero tiene **RLS deshabilitado**. Las
cuatro funciones previas y `consultas.referencia_destino` están instaladas.
`paciente_medicos` no existe. Se descartó el prototipo que usaba auditoría como
almacén de estados y solo compartía acceso: no cumplía el traspaso con cita.

El usuario eligió añadir **`consultas.traspaso_atencion` JSONB**. El SQL corregido
se entrega directamente en la conversación, sin archivo de migración ni tablas
nuevas. No se ejecutó SQL remoto. Tampoco se modifica ni se habilita RLS de
`audit_logs`, y no se depende de `paciente_medicos`.

Comportamiento implementado:

- **Buzón de traspasos** muestra recibidas/enviadas con paciente, expediente,
  fecha/hora propuestas, motivo, origen, receptor y respuesta. Los estados
  persistentes son pendiente, aceptada, rechazada y cancelada. La consulta y
  la referencia originales conservan sus datos, autoría y snapshot.
- Al enviar una nueva solicitud se exige hora, se consulta la ocupación y el
  trigger existente de fase 4 vuelve a comprobarla en el servidor. No se crea
  una cita ni se cambia el responsable mientras está pendiente.
- El receptor puede aceptar o rechazar; el solicitante puede cancelar mientras
  está pendiente. Cada transición guarda actor, fecha e historial en JSONB.
  Las referencias anteriores sin hora o metadatos siguen siendo legibles; al
  aceptarlas debe elegirse una hora. Sus nombres de origen se obtienen del
  catálogo actual al primer cambio de estado; se conservan los UUID originales.
  No se hace backfill de consultas históricas.
- Aceptar vuelve a leer la agenda bajo el **mismo bloqueo transaccional** de
  fase 4 (`stockmind_agenda:empresa:medico:fecha`). Una hora ocupada mantiene la
  solicitud pendiente; el diálogo permite consultar otra fecha y elegir otra
  hora antes de intentarlo de nuevo. Una lectura fallida o una agenda con
  inicios desconocidos bloquea la confirmación.
- Se crea una cita real y se cambian `pacientes.medico_usuario_id` y
  `pacientes.sucursal_id` en la misma transacción que la respuesta. La excepción
  de `sm_identidad_clinica` solo admite ese cambio desde el servidor cuando
  existe la aceptación y su cita correspondiente. Las demás identidades y
  snapshots conservan su protección. Las políticas restrictivas existentes y
  `sm_paciente` se conservan sin sustituirlos.
- Si el paciente tiene otras citas activas, se exige resolverlas en Agenda antes
  del traspaso: no se cancelan ni se dejan inaccesibles silenciosamente. Al
  aceptar una solicitud se cancelan las otras solicitudes pendientes de ese
  mismo paciente para evitar asignaciones incompatibles.
- `citas.consulta_id` continúa representando la atención realizada. Al guardar
  esa atención mediante `registrar_consulta`, el servidor vincula su consulta
  previa y la cita en JSONB, conserva el UUID de la atención receptora en la
  solicitud y protege el vínculo contra reemplazos. La plantilla nueva procede
  del receptor; las respuestas de origen no se copian a los campos nuevos.
- El contexto previo muestra motivo, hallazgos e indicaciones en solo lectura.
  Está disponible en el expediente por traspaso y en el formulario al entrar
  desde el buzón, Agenda, Sala de espera o una cita del expediente. Un fallo al
  leerlo permite reintentar y bloquea el guardado hasta resolverlo.
- El médico de origen conserva lectura autorizada desde el buzón después de
  aceptar. Solo el responsable actual puede iniciar la cita del receptor.
  Otros médicos, empresas, roles o clínicas no reciben acceso general al
  historial. Se comprueban membresías y especialidades en servidor. En DEV no
  hay llamadas remotas del buzón ni persistencia simulada.

Validación: 64 pruebas Flutter aprobadas de traspasos, referencia con agenda,
formulario e historial, perfiles, desarrollo y el directorio previo. `flutter analyze --no-pub --no-fatal-infos` termina sin
errores ni advertencias; conserva los avisos informativos existentes. Las pruebas
PostgreSQL se ejecutan con
`python3 database/tests/run_referral_sharing_tests.py SQL_FASE5`, contra una base
desechable en `/tmp:55445`, usuario `stockmind`. Reproducen las funciones, los
triggers y las políticas permisivas/restrictivas suministradas por el usuario;
el catálogo/resolución de plantillas y `sm_receptor_referencia` son fixtures
locales de su contrato. Comprueban estados, contexto, permisos, transferencia
atómica, alternativa de horario, rollback tras preparar la aceptación,
concurrencia entre aceptaciones y reservas normales en otras clínicas,
referencias antiguas sin hora, idempotencia, vínculo con la atención y
preservación del formulario original. La reinstalación no crea tablas ni cambia
auditoría. Esto no certifica el proyecto remoto.

Estado: **en curso** hasta ejecutar el SQL nuevo como propietario, desplegar el
cliente y probar con dos cuentas reales: enviar, cancelar/rechazar, ocupar el
horario entre envío y aceptación, aceptar otra hora, comprobar cita/asignación,
abrir el contexto desde Agenda y registrar una atención con su vínculo previo.
La revisión visual en navegador y con lector de pantalla sigue pendiente.
Sin duración ni jornada, la comprobación se limita a horas de inicio ocupadas;
no garantiza ausencia de solapamientos de intervalos ni horario laboral.
Cancelar una cita después de aceptar no revierte automáticamente la asignación.
La autenticación de la APK continúa expresamente diferida.

- Registrarse con correo/contraseña, confirmar e iniciar sesión. La sesión se restaura por Supabase; ya no depende de `profiles`. Sin membresías: “Registrar mi empresa” e invitaciones del correo confirmado. Varias membresías: elegir empresa y una sede autorizada. Cambiar contexto invalida los proveedores dependientes y los comandos pendientes de inventario. Cerrar sesión elimina el contexto y vuelve a Auth.
- Registrar empresa solicita tipo, nombre y primera sucursal (código, dirección, departamento y municipio). La BD conserva el consecutivo existente para `empresa.codigo`; el cliente no lo genera. Empresa, sede y membresías del fundador se crean en una transacción con `auth.uid()`. Seleccionar tipo no verifica legalmente la institución. Una membresía no representa una suscripción comercial.
- El administrador crea sedes y habilita especialidades del catálogo existente por sede. La fase 3 añade edición de formularios por clínica sin escritura pública al catálogo global. Restaurantes no pueden habilitar especialidades ni roles clínicos y no muestran el módulo clínico.
- Invitar por correo: seleccionar rol empresarial y, para cada sede, rol y especialidades (varias por médico). Cancelar una sede la omite. Caduca a los siete días; puede revocarse. El destinatario inicia sesión o registra una cuenta, confirma el mismo correo y acepta desde “Mi organización”. La BD bloquea la invitación durante la aceptación y comprueba correo, plazo, uso, empresa/sedes activas y la administración vigente del invitante. Las asignaciones proceden exclusivamente de la invitación almacenada. No hay creación administrativa de usuarios en Flutter; los invitados se registran mediante Auth.
- Médico: abre sus pacientes, agenda y formularios existentes. Se cargan solo especialidades habilitadas para ese médico y sede, conservando las secciones general/ginecología/emergencia existentes. Registrar paciente lo asigna explícitamente al médico actual; no crea una copia por cada médico. `creado_por` identifica al registrador; `paciente_medicos` identifica a quienes atienden.
- Secretaría: “Registro administrativo y agenda” permite seleccionar un médico, registrar paciente, agendar con sus especialidades y cancelar citas pendientes. No abre consultas ni expedientes clínicos generales. El administrador usa el directorio administrativo para asignar/revocar médicos; administrar no le permite consultar el historial clínico ni operar inventario. Para esos módulos necesita la membresía correspondiente.
- La asignación administrativa directa de atención exige que el administrador asigne al segundo médico en la sede; la fase 5 añade el traspaso controlado por aceptación con cita y cambio de responsable. Crear una consulta exige paciente, médico, sede y especialidad coherentes. Si proviene de una cita, consulta y cierre de cita son una sola transacción. Las consultas no se borran: las ediciones mantienen snapshots anteriores en auditoría inmutable.

## Preparación de hospitales (referencia histórica)

Aplicar `database/migrations/20261017_hospital_preparation.sql` después de la migración de organización y desplegar las funciones `provision-staff` y `change-temporary-password`, ambas con verificación JWT. Las funciones requieren `SUPABASE_URL`, `SUPABASE_ANON_KEY` y `SUPABASE_SERVICE_ROLE_KEY`; la clave privilegiada permanece exclusivamente como secreto del servidor.

“Preparar organización” reutiliza la primera sucursal como clínica central. El administrador registra personal con una contraseña temporal, habilita especialidades del catálogo y elige una plantilla versionada para cada una. Las siguientes clínicas y bodegas continúan siendo filas de `sucursales`. La cuenta creada no puede usar membresías hasta reemplazar su contraseña temporal; el primer inicio de sesión muestra obligatoriamente ese cambio.

Las respuestas específicas permanecen en `consultas.datos_adicionales`. Cada consulta guarda el identificador, versión y snapshot de su plantilla para conservar el formulario histórico aunque posteriormente cambie la configuración de la clínica.

## Autorización

`usuarios_empresa` y `usuarios_sucursales` se conservan. Los clientes no pueden escribir membresías, invitaciones, asignaciones ni especialidades de sede directamente. Solo las RPC autorizadas lo hacen. Las nuevas claves compuestas `NOT VALID` protegen escrituras futuras sin exigir limpiar datos antiguos antes del despliegue; después de reconciliar el histórico, validar las constraints.

Se comprueba actividad de empresa, sede y membresías en cada operación. No se confía en roles editables ni en `profiles`. RLS limita consultas a médicos asignados en sedes autorizadas, citas a su médico/secretaría y el inventario a su módulo y empresa. Los triggers validan relaciones incluso dentro de RPC privilegiadas. La auditoría registra actor Auth y valores antes/después desde servidor; una operación SQL privilegiada sin sesión registra actor NULL, sin inventar un usuario. Sus snapshots clínicos tampoco se vuelven accesibles por ser administrador.

La unicidad de `numero_expediente` pasa de global a `(empresa_id, numero_expediente)` para permitir numeraciones independientes entre instituciones. Un índice parcial conserva la unicidad de expedientes históricos todavía sin empresa; no se modifica ningún número. El DPI duplicado dentro de una empresa se rechaza en servidor con bloqueo transaccional, sin forzar la eliminación de duplicados históricos. La migración no fusiona pacientes automáticamente.

## Asignación administrativa de la cuenta de prueba

Primero identificar el UUID de la empresa elegida mediante el preflight; no elegir por posición ni recrear una empresa. Actualmente ambas instituciones indicadas carecen de sedes: un operador de BD debe crear explícitamente la primera sede **en la empresa elegida** con sus datos reales. Luego ejecutar `database/operations/assign_test_admin.sql` mediante psql con `-v empresa_id=UUID -v sucursal_id=UUID`, o adaptar sus parámetros explícitos en SQL Editor. El script comprueba correo confirmado y sede/empresa activas y coincidentes. No se ejecutó durante esta entrega.

Ejemplo de creación administrativa de la sede, sustituyendo todos los marcadores por datos reales y usando el UUID ya existente:

```sql
insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio)
values ('<UUID_EMPRESA_ELEGIDA>'::uuid,'<CODIGO>','<NOMBRE>','<DIRECCION>','<DEPARTAMENTO>','<MUNICIPIO>')
returning id;
```

Al entrar de nuevo, `test@mail.com` podrá administrar esa empresa y sede. Esto no le concede expedientes clínicos ni inventario. Para probar como médico, configurar su membresía de sede y especialidades mediante una invitación administrativa con el rol médico; después asignarle pacientes. Su rol empresarial de administrador puede conservarse seleccionándolo en la invitación.

## Pendientes históricos

No se asigna una empresa por defecto. Permanecen pendientes: empresa de pacientes, contactos, consultas, citas, productos, lotes, lecturas y movimientos; sede de estanterías/citas/consultas; identidad Auth de médicos guardados solo como texto; especialidades habilitadas de cada sede/médico; asignaciones paciente–médico; creador real de registros antiguos; pertenencia de recepciones/existencias/traslados anteriores. Los registros sin contexto no aparecen operativamente.

Reconciliar con evidencia administrativa mediante SQL privilegiado en transacciones, empezando por empresas/sedes y referencias padre. No derivar `medico_usuario_id` del nombre textual sin verificación. No rellenar `creado_por` con el médico atendiente ni alterar el historial previo de auditoría. Revisar duplicados de DPI y relaciones históricas cruzadas antes de validar las constraints compuestas. No hay conteos remotos verificados: obtenerlos con el preflight.

## Validación reproducible

- `flutter test --no-pub`: pruebas de Auth aisladas (registro con confirmación, login sin membresías, restauración, recuperación y logout), navegación y pruebas existentes de inventario/QR.
- `flutter analyze --no-pub --no-fatal-infos`: sin errores ni warnings; conserva avisos informativos de estilo del proyecto.
- Iniciar PostgreSQL temporal en `/tmp`, puerto `55439`, usuario `stockmind`; ejecutar `python3 database/tests/run_organization_tests.py`. Crea/elimina una base aleatoria; nunca lee `.env` ni toca Supabase remoto. Verifica preservación, rollback del onboarding, invitaciones vencidas/revocadas, aceptación concurrente de un solo uso, correo incorrecto, autoescalamiento, aislamiento de empresas, asignaciones múltiples/revocadas, secretaria/admin sin consultas, vínculo transaccional de cita, auditoría e inventario por tenant (incluido un usuario miembro de dos empresas).
- `node supabase/functions/send-staff-invitation/index.test.mjs` (Node 22 con `stripTypeScriptTypes`): comprueba el código Edge real con Auth/BD/transporte simulados, autorización, expiración, revocación, secretos, errores del proveedor y que el destinatario proviene de la BD. No sustituye el despliegue y validación de Deno/Supabase ni el envío real.
- `database/tests/organization_fixture.sql` reproduce el esquema suministrado para pruebas, no es una migración de producción. Las pruebas PostgreSQL simulan identidades JWT y usan el rol real `authenticated` para comprobar RLS; las credenciales y correos sintéticos están solo en pruebas.
