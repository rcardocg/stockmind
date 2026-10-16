# Configuración sobre la base actual — empresa y QR de consulta

Esta es la ruta vigente para la fase acordada. **No ejecutar `install_missing_stockmind.sql` ni las tres migraciones grandes.** No se aplicó SQL remoto desde el agente.

## Qué ejecutar en Supabase

Proyecto del `.env` de esta app: `rbftvirewtzhbiwhwqtu`. Respaldar antes de cambiar la base.

1. SQL Editor, rol `postgres`: pegar y ejecutar **completo** `database/operations/01_base_organization.sql`.
2. Solo si el primero termina correctamente: otra consulta con **todo** `database/operations/02_base_qr_query.sql`.
3. Reiniciar la app con el código actualizado.

Son aproximadamente 150 líneas en total. Añaden **una columna** opcional `empresa.qr_tipos` y **cinco funciones**: `stockmind_acceso`, `organizacion_operar`, `crear_empresa_con_qr`, `configurar_qr`, `consultar_qr`. No crean tablas, roles ni schemas, no cambian propietarios ni políticas RLS, no borran filas y no asignan empresa a datos históricos. Las empresas existentes quedan sin preferencia QR hasta que su administrador la configure. Las nuevas empresas requieren esa elección.

Cada archivo tiene su propia transacción; si falla, se revierte ese archivo. No repetir un archivo que ya terminó correctamente: usa CREATE FUNCTION deliberadamente para rechazar sobreescribir instalaciones previas. Si falla el segundo, conservar el primero y revisar el error concreto. Ambos notifican a PostgREST únicamente tras confirmar su transacción.

Comprobación de instalación (solo lectura):

```sql
select
 to_regprocedure('public.organizacion_operar(text,jsonb)'),
 to_regprocedure('public.crear_empresa_con_qr(jsonb,text[])'),
 to_regprocedure('public.configurar_qr(uuid,text[])'),
 to_regprocedure('public.consultar_qr(uuid,uuid,text,uuid,boolean)');
```

Los cuatro resultados deben estar presentes. No se necesita `existencias` ni `invitaciones_personal` en esta fase.

## Qué queda funcionando

- Cuenta Auth existente y confirmada → consulta autorizada de sus empresas, membresías, sucursales y asignaciones. Si no tiene membresías, puede registrar su empresa.
- Alta de empresa, primera sucursal, membresía de administrador y asignación de administrador de sucursal en una transacción, con actor y fecha en `audit_logs`. Duplicados por nombre se rechazan; nunca se enlaza automáticamente una empresa preexistente a otra cuenta.
- Un administrador puede crear otra sucursal; no se asigna ningún otro usuario automáticamente. Gestionar invitaciones y personal queda pendiente.
- Administrador de empresa o usuario con asignación activa de inventario puede seleccionar una sucursal autorizada y consultar el almacén. El servidor vuelve a verificar membresías, empresa activa y sucursal activa en cada consulta.
- Catálogo, lotes y estanterías ya persistidos: consulta y QR con el formato existente `stockmind:v1:tipo:UUID`, visualización, PDF e impresión existentes. Consulta no inserta etiquetas ni registros. Un lote sin ubicación mantiene ese estado; una estantería de otra sucursal se rechaza.
- La preferencia se configura por empresa y queda auditada. Etiquetas anteriores siguen siendo consultables aunque su tipo deje de habilitarse para generación.

No hay cantidades en este esquema. La interfaz lo indica; no muestra cero unidades ni llama a tablas operativas ausentes. Ingresos/retiros/traslados por cantidades, registro/edición de catálogo y ubicaciones, invitaciones y módulos clínicos avanzados permanecen pendientes en este modo. El código de esos recorridos se conserva para fases posteriores; los perfiles DEV conservan su previsualización aislada. Este modo lo anuncia el servidor, no se infiere de un fallo de red.

Las nuevas RPC validan permisos en servidor y están restringidas a `authenticated`. No se conceden privilegios de escritura sobre tablas a Flutter. Se conservan las políticas existentes: no se ha auditado su configuración real ni se afirma que protejan otros accesos externos a la app. Revisarlas por separado si hay exposición directa de tablas.

## Prueba manual concreta

1. Iniciar sesión con la cuenta confirmada existente. No repetir signup ni crear usuarios de prueba en producción.
2. Si no hay membresías reales: **Registrar mi empresa**, completar datos, elegir QR y guardar una vez. Debe aparecer una empresa y una primera sucursal. Si aparece “ya existe”, actualizar la carga y verificar la pertenencia antes de repetir; no asumir propiedad por el nombre.
3. Seleccionar empresa y sucursal → **Inventario**. Debe aparecer el aviso de consulta, sin errores de recepciones/invitaciones inexistentes. Abrir Productos: información real y existencias no registradas, nunca un saldo inventado.
4. Usar productos/lotes/estanterías que ya tengan empresa/sucursal asignadas correctamente. Si no hay registros, la lista queda vacía: no se atribuyen históricos sin empresa. Para una empresa existente sin preferencia, **Configurar códigos QR** antes de generar.
5. En Etiquetas QR, seleccionar registro y generar. Copiar el código, cerrar, abrir **Leer etiqueta QR** y pegarlo. Debe mostrar el mismo registro, vencimiento y ubicación registrada, sin botones de retiro/traslado. Repetir escaneo no crea movimientos ni auditoría de inventario.
6. Escanear un UUID ajeno, inexistente o una estantería de otra sucursal: error, sin datos del otro negocio. Cambiar preferencia desde organización y verificar que se conserva al volver.

## Evidencia local

`python3 database/tests/run_base_schema_tests.py` prueba ambos archivos sobre el fixture del esquema actual, con un instalador NOSUPERUSER/NOBYPASSRLS en una base temporal: alta atómica, rechazo de duplicados, sucursal ajena, lectura QR sin escrituras, preferencias y etiquetas antiguas, auditoría, revocación de membresía y preservación histórica. La base de prueba añade al fixture antiguo el default de fecha de auditoría que sí aparece en el esquema real compartido. No lee `.env` ni modifica Supabase.

`flutter test --no-pub --concurrency=1 test/base_schema_test.dart` usa el router real y HTTP simulado: cuenta existente → alta de empresa → selección → catálogo → generación y lectura manual QR. Rechaza llamadas a endpoints no previstos. No demuestra persistencia remota ni verifica cámara física, correo o impresora.

Resultado: 40 pruebas de regresión Flutter aprobadas y una prueba nueva del recorrido base aprobada, incluida la transición a DEV. Las pruebas SQL anteriores también pasaron. No se aplicaron estos cambios en Supabase ni se registraron cuentas o empresas remotas.

## Archivos de esta fase

- SQL: `database/operations/01_base_organization.sql`, `database/operations/02_base_qr_query.sql`. El archivo grande anterior solo se marcó como archivado.
- Repositorios/servicios/contexto: `lib/repositories/organization_repository.dart`, `lib/repositories/inventory_flow_repository.dart`, `lib/services/supabase_service.dart`, `lib/providers/inventory_flow_provider.dart`, `lib/navigation/app_router.dart`.
- Pantallas: `lib/screens/organization/organization_screen.dart`; en `lib/screens/warehouse/`: `warehouse_home_screen.dart`, `inventory_list_screen.dart`, `inventory_qr_screen.dart`, `inventory_flow_screen.dart`, `register_product_screen.dart`, `shelves_screen.dart`; tarjeta `lib/widgets/inventory_card.dart`.
- Pruebas: `test/base_schema_test.dart`, adaptación del simulador existente `test/widget_test.dart`, `database/tests/run_base_schema_tests.py`.

No se cambió login/logout en esta fase, ni formularios o lógica clínica. Las modificaciones previas del solapamiento visual y de errores de registro siguen en el árbol de trabajo.
