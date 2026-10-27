# Organización y atención de pacientes

Implementación local: Flutter + funciones PostgreSQL transaccionales + RLS. No se ejecutaron cambios sobre Supabase remoto ni se asignó `test@mail.com` a una empresa. No se duplicaron Sanatorio Hutatlan ni Hospital rusbel. No se incorporaron cobros ni dependencias Flutter.

## Revisión y despliegue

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
| 3. Formularios configurables | Pendiente | Ajustar los campos JSONB y ampliar plantillas sin alterar consultas históricas. |
| 4. Referencias con agenda | Pendiente | Comprobar la disponibilidad del médico receptor antes de coordinar la atención. |
| 5. Buzón de traspasos | Pendiente | Solicitar y aceptar el traspaso con disponibilidad y contexto de la consulta previa. |

La redirección de autenticación de la APK permanece diferida por decisión del
usuario. El siguiente bloque de implementación es la fase 3.

- Registrarse con correo/contraseña, confirmar e iniciar sesión. La sesión se restaura por Supabase; ya no depende de `profiles`. Sin membresías: “Registrar mi empresa” e invitaciones del correo confirmado. Varias membresías: elegir empresa y una sede autorizada. Cambiar contexto invalida los proveedores dependientes y los comandos pendientes de inventario. Cerrar sesión elimina el contexto y vuelve a Auth.
- Registrar empresa solicita tipo, nombre y primera sucursal (código, dirección, departamento y municipio). La BD conserva el consecutivo existente para `empresa.codigo`; el cliente no lo genera. Empresa, sede y membresías del fundador se crean en una transacción con `auth.uid()`. Seleccionar tipo no verifica legalmente la institución. Una membresía no representa una suscripción comercial.
- El administrador crea sedes y habilita especialidades del catálogo existente por sede. No se añadió editor dinámico ni escritura pública al catálogo global. Restaurantes no pueden habilitar especialidades ni roles clínicos y no muestran el módulo clínico.
- Invitar por correo: seleccionar rol empresarial y, para cada sede, rol y especialidades (varias por médico). Cancelar una sede la omite. Caduca a los siete días; puede revocarse. El destinatario inicia sesión o registra una cuenta, confirma el mismo correo y acepta desde “Mi organización”. La BD bloquea la invitación durante la aceptación y comprueba correo, plazo, uso, empresa/sedes activas y la administración vigente del invitante. Las asignaciones proceden exclusivamente de la invitación almacenada. No hay creación administrativa de usuarios en Flutter; los invitados se registran mediante Auth.
- Médico: abre sus pacientes, agenda y formularios existentes. Se cargan solo especialidades habilitadas para ese médico y sede, conservando las secciones general/ginecología/emergencia existentes. Registrar paciente lo asigna explícitamente al médico actual; no crea una copia por cada médico. `creado_por` identifica al registrador; `paciente_medicos` identifica a quienes atienden.
- Secretaría: “Registro administrativo y agenda” permite seleccionar un médico, registrar paciente, agendar con sus especialidades y cancelar citas pendientes. No abre consultas ni expedientes clínicos generales. El administrador usa el directorio administrativo para asignar/revocar médicos; administrar no le permite consultar el historial clínico ni operar inventario. Para esos módulos necesita la membresía correspondiente.
- Compartir atención exige que el administrador asigne al segundo médico en la sede. Crear una consulta exige paciente, médico, sede y especialidad coherentes. Si proviene de una cita, consulta y cierre de cita son una sola transacción. Las consultas no se borran: las ediciones mantienen snapshots anteriores en auditoría inmutable.

## Preparación de hospitales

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
