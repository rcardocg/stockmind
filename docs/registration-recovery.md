# Registro: diagnóstico y recuperación

## Verificación real (16 de octubre de 2026)

Flutter carga `.env` en `AppEnv.load()` y pasa su URL/clave pública a `Supabase.initialize`. PostgREST usa el esquema `public` predeterminado. El proyecto configurado en este checkout es **rbftvirewtzhbiwhwqtu.supabase.co**. No se imprimieron claves ni se usaron credenciales privilegiadas. Si el teléfono ejecuta una compilación anterior con otro `.env`, comprobar también la URL de esa compilación.

`python3 database/operations/check_app_supabase.py` realizó consultas remotas de solo lectura: Auth settings HTTP 200; empresa, sucursales, usuarios_empresa y usuarios_sucursales HTTP 200 (limit=0, sin leer filas); invitaciones_personal HTTP 404/PGRST205. GET de RPC con argumentos deliberadamente inválidos devolvió PGRST202 para crear_empresa_con_qr, organizacion_operar, configurar_qr y consultar_qr. No se ejecutaron operaciones de registro. OpenAPI devolvió HTTP 401.

Estas comprobaciones usan el rol público, no la sesión de la cuenta afectada. Las RPC están restringidas a `authenticated` por las migraciones; por ello el resultado anónimo **no demuestra** su ausencia física ni su comportamiento autenticado. Junto con los errores reportados por el usuario, confirma un problema de exposición/despliegue pendiente de contrastar con el catálogo PostgreSQL. No se verificó la existencia/confirmación/membresías reales de esa cuenta: no se dispone de su sesión ni acceso SQL administrativo.

## Dos pasos independientes

1. `LoginScreen` llama `auth.signUp`: crea identidad Auth o devuelve error; puede requerir confirmar correo antes de tener sesión. No crea empresas ni membresías. Supabase puede ocultar si un correo ya existe; una respuesta de signup no prueba por sí sola que se creó otra cuenta. La pantalla informa confirmación y permite iniciar sesión con la cuenta existente.
2. Con sesión, `OrganizationScreen.createCompany` llama `public.crear_empresa_con_qr` con **p_datos jsonb y p_tipos text[]**. La definición está en `20261016_inventory_qr.sql`; delega a `organizacion_operar('crear_empresa',p_datos)` de `20261015_organization_care.sql`: crea empresa, primera sucursal y ambas membresías; después guarda QR. Todo sucede en una sola transacción. PGRST202 rechaza antes de ejecutar esa función: ese intento no creó esas filas. Esto no permite concluir qué guardaron intentos anteriores.

`invitaciones_personal` se crea en `20261015_organization_care.sql`, con RLS y políticas de administrador/destinatario. Flutter la lee durante `reload`. Antes, un error allí impedía asignar a la pantalla las membresías ya consultadas, dejaba listas vacías y mostraba ausencia falsa. Ahora los errores de invitaciones se muestran por separado. Una consulta crítica fallida no muestra ausencia de membresías ni habilita crear empresa; permite reintentar solo la carga. El mensaje de ausencia se basa en membresías propias activas obtenidas correctamente. No se repite signup para continuar registrando empresa.

## Migración necesaria: determinar antes de ejecutar

Ejecutar `database/operations/registration_preflight.sql` en SQL Editor **del mismo proyecto**. Inspecciona objetos, firmas, parámetros, permisos y RLS. El último SELECT permite comprobar la cuenta afectada introduciendo su correo; no devuelve cuentas si se deja vacío.

- Si faltan los objetos en el catálogo, hay migraciones pendientes. Revisar la cadena existente `20261011_inventory_flow.sql` → `20261015_organization_care.sql` → `20261016_inventory_qr.sql` contra la base actual y probarla en una copia. No repetir una migración parcialmente desplegada ni aplicar toda la cadena a ciegas: incluye cambios administrativos y clínicos. Preparar una migración correctiva para los objetos concretos faltantes si el despliegue es parcial.
- Si la función existe con otra firma, esquema o parámetros, comparar `pg_get_functiondef` con las definiciones locales. La llamada Flutter ya coincide con la firma local `public.crear_empresa_con_qr(p_datos jsonb,p_tipos text[])`; no cambiarla por otra operación que omita QR.
- Si existen definición y firma correctas, comprobar EXECUTE para authenticated, SELECT/RLS de invitaciones y que public esté expuesto en API Settings. Solo después considerar recargar la caché de PostgREST (`NOTIFY pgrst, 'reload schema'`) y repetir la petición autenticada. No refrescar caché como sustituto de crear objetos ausentes ni desactivar RLS.

No se añadieron ni aplicaron migraciones ni se modificó el proyecto remoto. Falta acceso al catálogo administrativo para elegir una corrección SQL segura. Los scripts de inspección no crean objetos alternativos.

## Prueba manual después de resolver el despliegue

1. Si la cuenta ya existe, iniciar sesión con ella; no repetir signup. Si falta confirmación, confirmar el correo. Comprobar la cuenta y sus membresías con el SELECT indicado antes de crear otra empresa.
2. En Mi organización, si falla invitaciones, debe aparecer su error específico. Si las membresías se cargan correctamente, las empresas existentes permanecen seleccionables. Si falla membresías, debe verse error de carga, sin afirmar que no existen.
3. Si la cuenta realmente no tiene empresa, registrar empresa/sucursal y preferencia QR una sola vez. Éxito: una empresa, una primera sucursal, una membresía de empresa y una de sucursal, y preferencia QR guardada. Si falla conexión con resultado incierto, reintentar **carga** para comprobar resultados antes de repetir creación. La RPC existente rechaza nombres de empresa duplicados.
4. Reabrir Mi organización: la empresa debe seguir disponible. Probar una cuenta existente en el formulario Auth: error claro o mensaje neutral de confirmación, nunca empresa creada automáticamente; el estado de carga debe liberarse.

Pruebas Flutter con HTTP simulado y router real verifican error de tabla separado de membresías (vacías y existentes), error de membresías, continuación desde cuenta existente, PGRST202 sin repetición de RPC al recargar y errores Auth. No equivalen a un registro autenticado remoto ni verifican entrega de correo.

Resultado: 36 pruebas aprobadas entre `widget_test.dart`, `development_access_test.dart` e `inventory_qr_test.dart`, con un solo trabajador; luego se repitieron las 17 de widgets tras el último ajuste y pasaron. Análisis de los cuatro archivos Dart de esta fase sin errores ni advertencias (23 avisos informativos). `git diff --check` sin errores. Las consultas API remotas anteriores sí se realizaron contra el proyecto real; el catálogo SQL sigue sin verificar.
