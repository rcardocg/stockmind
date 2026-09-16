# StockMind · FASE 1 (Conexión a Supabase — Módulo Clínico)

> Documento de seguimiento: qué está implementado, qué **tienes que testear tú** y qué **cambios quedan pendientes**.

---

## 1. Qué quedó implementado (Fase 1 / Conectar + Clínica)

| Área | Estado |
|---|---|
| Conexión a Supabase (cloud) vía `.env` (`AppEnv`) | ✅ Listo |
| `SupabaseService` con el esquema clínico (`pacientes`, `citas`, `consultas`) | ✅ Listo |
| `SupabaseAuthService` (login, signup, logout, sesión) | ✅ Listo (sin cambios) |
| Estado global con Riverpod (auth, patient; appointment y consulta con repos) | ✅ Listo |
| `AuthGuard.canNavigate` con roles reales | ✅ Listo |
| Login / Registro funcionales | ✅ Listo |
| Listado de pacientes con datos reales | ✅ Listo |
| Modelos: `Patient`, `Appointment`, `Consulta`, `ContactoEmergencia`, `ConsultaSintoma`, `ArchivoConsulta` | ✅ Listo |
| Repositorios: `Patient`, `Appointment`, `Consulta` (reales) + DELETE en service y repos | ✅ Listo |
| CRUD de pacientes: alta, listado/búsqueda, edición y eliminación | ✅ Listo |
| Expediente de paciente con pestañas (Información / Consultas) + consultas (listar/crear/eliminar) | ✅ Listo |
| Agenda de citas con calendario (`table_calendar`) + alta de citas con paciente/hora/motivo | ✅ Listo |
| Pantallas placeholder: warehouse, admin | ❌ Placeholder |

### Esquema usado (tablas clínicas en Supabase cloud)

Las tablas se administran **directamente en el proyecto cloud de Supabase** (SQL Editor / Studio). `supabase/migrations/` y `seed.sql` fueron **eliminados**; ya no hay stack local de Supabase CLI.

- `pacientes` — expediente y datos personales del paciente.
- `contactos_emergencia` — contacto de emergencia (1:1 con paciente).
- `consultas` — controles obstétricos (G/P/A/C, FPP, signos vitales, dx/tto/plan).
- `consulta_sintomas` — síntomas marcados como presentes/ausentes por consulta.
- `archivos_consulta` — archivos adjuntos (URL/tipo/nombre).
- `citas` — citas por paciente (fecha, hora, motivo).
- `audit_logs` — auditoría automática de cambios (no lo escribe la app).

> Perfil **CLINIC**: este es el único conjunto de datos que puede leer/modificar (RLS definida en cloud). Warehouse y Admin se completan en una fase posterior con `audit_logs` y la información de los sensores.

---

## 2. Configuración previa (lo haces tú con terminal)

```bash
# 1. Poner tus credenciales reales de Supabase cloud
cp .env.example .env
#   Abre .env y pega:
#   SUPABASE_URL   → panel del proyecto → Settings → API → Project URL
#   SUPABASE_ANON_KEY → Settings → API → anon public key

# 2. Ejecutar la app
flutter pub get
flutter run
```

> ⚠️ Sin URL/anon key reales las lecturas y el login fallarán (400/401).

---

## 3. Checklist de pruebas manuales (debes hacerlo tú)

> El usuario admin/CLINIC lo creas desde Supabase Auth (Authentication → Users). El rol se resuelve desde la tabla `profiles`.

- [ ] **Login CLINIC**: entra y debe redirigir a `/clinic/home`.
- [ ] **Login con contraseña incorrecta**: muestra mensaje de error.
- [ ] **Sesión persistente**: cierra la app y vuelve a abrirla → no debe pedir login (restaura sesión).
- [ ] **Logout** desde `CustomAppBar`: vuelve a `LoginScreen` y limpia la sesión.
- [ ] **Lista de pacientes** (`/clinic/patients`): carga los registros de la tabla `pacientes` del cloud (puede estar vacía). Buscar por nombre/expediente/correo funciona.
- [ ] **Alta de paciente** (botón "+ Nuevo Paciente" en el directorio): el formulario valida expediente y nombre, guarda contra `pacientes` y vuelve al directorio (refrescado).
- [ ] **Expediente** (tocar un paciente): la pestaña **Información** muestra los datos; "Editar Datos" guarda cambios; el botón rojo elimina el paciente (con confirmación).
- [ ] **Pestaña Consultas**: lista consultas del paciente; "Nueva Consulta" registra G/P/A/C, FPP, UR, peso, PA, AU, FCF, Dx/Tto/Plan; el icono rojo elimina la consulta.
- [ ] **Agenda de Citas** (`/clinic/appointments`): el calendario mensual marca los días con citas; al tocar un día se listan con hora/motivo/paciente; "Nueva Cita" agrega con paciente, fecha, hora y motivo.
- [ ] **RLS (CLINIC)**: insertar un paciente en `pacientes` (debe poder); modificar una tabla de warehouse (debe fallar → RLS lo bloquea).
- [ ] **Studio cloud** (tabla `pacientes`, `citas`, `consultas`): revisa filas e inserta datos de prueba desde el SQL Editor para validar la app.

> 💡 **Cómo crear datos para probar:** usa el **SQL Editor / Table Editor** del proyecto cloud. No hay datos hardcodeados en la app por regla.

---

## 4. Cambios que DEBES hacer tú (datos / credenciales)

1. **Poner en `.env` la URL y la anon key reales** de tu proyecto Supabase cloud.
2. **Asegurar que el esquema** de tablas clínicas exista en el cloud (no se incluyen migraciones: las defines tú en el SQL Editor).
3. **Crear el usuario CLINIC** (o asignar rol) en Supabase Auth → `profiles.role = 'CLINIC'` para poder entrar.
4. `.env` queda versionado por ser curso; la anon key no es un secreto real. En producción muévelo fuera del repo.

---

## 5. Cambios / deudas técnicas pendientes (para el desarrollador)

> Orden sugerido de menor a mayor prioridad.

1. **Pantallas placeholder restantes**:
   - Módulo **warehouse** y **admin** (se completan junto a `audit_logs` y los datos de sensores).
2. **Servicios de `contactos_emergencia`, `consulta_sintomas` y `archivos_consulta`**: los modelos existen; falta el CRUD y la subida de archivos. También faltaría la pestaña de contacto de emergencia en el expediente.
3. **Navegación protegida real**: `AuthGuard.canNavigate` ya valida roles, pero `MaterialApp.routes` no usa guardias. Migrar a **GoRouter** con `redirect` según rol.
4. **Asignación de rol al registrar**: hoy todo usuario nuevo queda `CLINIC`. El admin debería asignar `WAREHOUSE`/`CLINIC` en `profiles.role`.
5. **Movimientos y sensores (warehouse)**: tablas y lógica de stock en una fase posterior.
6. **Pruebas unitarias/integración**: no hay aún. Sugerencia: mockear `SupabaseClient` y testear repositorios/servicios.
7. **Email confirmation**: si el cloud la exige, ajustar flujo (`resend`, redirección).

---

## 6. Archivos creados / modificados

**Eliminados**
- `supabase/migrations/` y `supabase/seed.sql` (stack local de Supabase CLI ya no se usa).

**Modificados**
- `.env` y `.env.example` (formato cloud: `SUPABASE_URL` + `SUPABASE_ANON_KEY`).
- `lib/config/app_env.dart` (default a cloud, carga de `.env`, aviso si hay placeholders).
- `lib/config/constants.dart` (sin placeholders de Supabase).
- `lib/main.dart` (Supabase.initialize con `publishableKey` + restore de sesión).
- `lib/models/patient_model.dart` y `appointment_model.dart` (esquema nuevo de `pacientes`/`citas`).
- `lib/services/supabase_service.dart` (pacientes, citas, consultas + `deletePatient`/`deleteConsulta`).
- `lib/services/auth_service.dart` (sin cambios funcionales).
- `lib/repositories/patient_repository.dart`, `appointment_repository.dart` (esquema nuevo).
- `lib/repositories/consulta_repository.dart` (+ `deleteConsulta`).
- `lib/repositories/medicine_repository.dart` (→ placeholder sin BD).
- `lib/providers/app_providers.dart`, `patient_provider.dart` (+ alta/edición/borrado de paciente).
- `lib/providers/appointment_provider.dart` y `consulta_provider.dart` (nuevos).
- `lib/screens/clinic/patients_list_screen.dart` (FAB "Nuevo Paciente" + navegación a expediente).
- `lib/screens/clinic/add_patient_screen.dart` (formulario real de alta).
- `lib/screens/clinic/patient_detail_screen.dart` (expediente con pestañas Información/Consultas).
- `lib/screens/clinic/appointments_screen.dart` (agenda con `table_calendar`).
- `lib/navigation/app_router.dart` (ruta `PATIENT_DETAIL` recibe `Patient`).
- `lib/screens/clinic/clinic_home_screen.dart` (sin tile duplicado de alta).
- `lib/widgets/patient_card.dart`, `appointment_card.dart` (nombre de paciente en citas).
- `pubspec.yaml` (+ `table_calendar`).
- `README.md`

**Nuevos**
- `lib/models/consulta_model.dart`, `contacto_emergencia_model.dart`, `consulta_sintoma_model.dart`, `archivo_consulta_model.dart`.
- `lib/widgets/consulta_card.dart`.

---

## 7. Nota sobre `rules.md`

`rules.md` prohíbe (para la IA) terminal, conectar BDs y datos sintéticos. Para esta fase se autorizó **puntualmente**:
- Conexión real a Supabase cloud (la capa de datos clínica).
- Borrado de la carpeta `supabase/` mediante comando de terminal (preguntado antes de ejecutar).
- Añadir la dependencia `table_calendar` a `pubspec.yaml` (calendario de citas) y ejecutar `flutter pub get` / `flutter analyze` (preguntado antes de cada comando).

Si querés que próximas fases sigan así, conviene actualizar `rules.md` añadiendo una sección "Fase 2+/Backend" en lugar de autorizar caso por caso.