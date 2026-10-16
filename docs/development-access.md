# Accesos temporales a perfiles

Los accesos **DEV LOGIN · NO TOCAR** se mantienen durante la revisión de perfiles y del proceso. No retirarlos al añadir autenticación, organización o QR sin que el usuario solicite retirarlos.

En una ejecución de desarrollo (`flutter run -d chrome --no-pub`), la pantalla de login ofrece **Entrar como CLINIC**, **Entrar como WAREHOUSE**, **Entrar como ADMIN**, **Módulo Clínico Ginecología** y **Módulo Clínico Emergencia**. Si hay una sesión restaurada, **Mi organización** ofrece el botón **Ver perfiles de desarrollo**.

Desde ADMIN, **Abrir almacén** abre el warehouse actual. También puede abrirse directamente con WAREHOUSE. Se conservan recepción, existencias/salidas, traslados, historial, reposición, productos, registro directo de producto, ubicaciones y QR. **Cambiar perfil** vuelve al selector desde cualquier pantalla temporal.

Estos accesos permiten visualizar las pantallas y abrir sus formularios sin preparar una sesión o empresa. Las vistas están vacías: no se inventan registros ni métricas de empresas. Las operaciones de desarrollo no consultan ni escriben Supabase; para trabajar con registros persistidos se conserva el inicio de sesión y la selección de organización existentes. Salir de la vista temporal no cierra una sesión real que ya estuviera abierta. Los comandos locales no se transfieren a una sesión real; tampoco se descarta un comando real pendiente al intentar entrar en desarrollo.

La rama temporal está limitada a compilaciones de desarrollo. Las rutas y permisos de sesiones reales y las políticas PostgreSQL no se modificaron.

Prueba manual: abrir login → ADMIN → Abrir almacén → Recibir productos → abrir el borrador → Volver → recorrer las pestañas → Cambiar perfil → WAREHOUSE → Registrar producto/QR → Cambiar perfil → CLINIC y especialidades.

Validación puntual, con un único trabajador y sin PostgreSQL:

```bash
flutter test --no-pub --concurrency=1 test/development_access_test.dart
```
