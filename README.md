# StockMind - Documentación Técnica

Sistema modular en Flutter para la gestión integral de inventario farmacéutico, almacén y atención clínica bajo principios de **Clean Architecture**.

---

## Índice

1. [Reglas de Desarrollo para AI y Desarrolladores](#1-reglas-de-desarrollo-para-ai-y-desarrolladores)
2. [Arquitectura](#2-arquitectura)
3. [Sistema Único de Temas y Estilos](#3-sistema-único-de-temas-y-estilos)
4. [Paleta de Colores Oficial](#4-paleta-de-colores-oficial)
5. [Estructura de Carpetas](#5-estructura-de-carpetas)
6. [Roles y Permisos](#6-roles-y-permisos)
7. [Status Actual (Fase 1)](#7-status-actual-fase-1)
8. [Cómo Ejecutar (Supabase Cloud)](#8-cómo-ejecutar-supabase-cloud)
9. [Sobre el esquema de base de datos](#9-sobre-el-esquema-de-base-de-datos)
10. [Próximos Pasos (Fase 2)](#10-próximos-pasos-fase-2)

---

## 1. Reglas de Desarrollo para AI y Desarrolladores

> [!IMPORTANT]
> **Antes de realizar cualquier cambio en el código**, consulta el archivo de directrices obligatorias:
> **[rules.md](rules.md)**
>
> **Puntos clave de `rules.md`:**
> - **Sin terminal:** Terminal y comandos de consola estrictamente deshabilitados para el asistente.
> - **Sin lógica de negocio inventada:** La IA solo define contratos, interfaces, modelos, placeholders y componentes visuales.
> - **Sin datos sintéticos:** Prohibido hardcodear mock data. Usar listas vacías (`[]`) y modelos vacíos/null con logs.
> - **Estilos unificados:** Todo el estilo, tema y colores residen **única y exclusivamente** en [`lib/config/theme.dart`](lib/config/theme.dart)
> - **Sin dependencias externas no autorizadas:** No tocar `pubspec.yaml`.

---

## 2. Arquitectura

### Revisión de arquitectura y usabilidad (octubre de 2026)

- El flujo activo parte de `main.dart`, utiliza `navigation/app_router.dart` y las pantallas de `screens/`. Los providers de Riverpod enlazan repositorios y servicios; esta separación permite ajustar la interfaz sin cambiar reglas clínicas o de inventario.
- `core/routes/` y `features/` conservan un flujo alternativo que no está conectado al punto de entrada actual. Conviene consolidarlo cuando se migre la navegación, evitando mantener dos implementaciones de autenticación.
- `core/theme/app_theme.dart` es una reexportación de compatibilidad, no un segundo tema. La fuente visual sigue siendo `config/theme.dart`.
- `AuthGuard` existe, pero el router activo no lo aplica. Su integración requiere una revisión específica de sesión y permisos; la selección de pantalla por rol no sustituye la autorización.
- El README y algunas cabeceras describen módulos como pendientes aunque ya existen repositorios y servicios reales. Las restricciones de placeholders de `rules.md` también difieren de la integración actual: deben reconciliarse antes de ampliar el backend.
- Ajustes de interfaz: roles legibles en español, accesos administrativos claros, ancho limitado en paneles de administración y almacén, acción principal de registro de producto, estados de carga/error del resumen y métricas clínicas en dos columnas en pantallas estrechas. Sin nuevas dependencias ni datos sintéticos.

- **Clean Architecture** con estricta separación de responsabilidades:
  - **Models** → **Repositories** → **Services** → **UI (Screens & Widgets)**
- Cada capa es independiente, desacoplada y fácilmente testeable.
- Los repositorios abstraen las fuentes de datos para permitir el cambio o integración de servicios externos (como Supabase o APIs REST) sin afectar la lógica visual.
- Navegación modular con soporte preliminar de control de acceso basado en roles (**RBAC**).

---

## 3. Sistema Único de Temas y Estilos

Toda la definición estética y visual de la aplicación se encuentra centralizada en:
**[`lib/config/theme.dart`](lib/config/theme.dart)**

Incluye:

- **Paleta de Colores Oficial:** ver [Paleta de Colores Oficial](#4-paleta-de-colores-oficial).
- **Componentes Estilizados:** `InputDecorationTheme`, `CardTheme`, `AppBarTheme`, `ElevatedButtonTheme`, `FilledButtonTheme`, `OutlinedButtonTheme`, `TextButtonTheme`, `DialogTheme`, `BottomNavigationBarTheme`, `TabBarTheme`, `SnackBarTheme`.
- **Regla:** Queda prohibido crear archivos duplicados de tema (como el anterior `core/theme/app_theme.dart`).
- Fuente única de verdad: clase `AppTheme` con método `lightTheme()` (Material 3).

---

## 4. Paleta de Colores Oficial

Fuente: [`lib/config/theme.dart`](lib/config/theme.dart) (`class AppTheme`).

### 4.1 Colores de marca

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Azul StockMind | `primary` | `#2563EB` | Acciones principales, botones, elementos seleccionados e interactivos |
| Cian StockMind | `secondary` | `#06CFE8` | Acentos, estados activos secundarios, elementos tecnológicos y gradientes |
| Morado StockMind | `brandPurple` | `#9B4DE8` | Identidad / inteligencia asistida (IA). Acento, no dominante |

### 4.2 Estados

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Éxito | `success` | `#22C55E` | Estado satisfactorio / completado |
| Advertencia | `warning` | `#F59E0B` | Advertencia general |
| Error | `error` | `#F45B69` | Error, riesgo o acción destructiva |
| Pendiente | `pending` | `#F59E0B` | Citas pendientes / agenda |
| Información | `info` | `#06CFE8` | Mensajes informativos (derivado de paleta principal) |

### 4.3 Superficies y fondos

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Fondo principal | `background` | `#F7F9FC` | Fondo de `Scaffold` (blanco frío / gris muy claro) |
| Superficie | `surface` | `#FFFFFF` | Tarjetas, modales, AppBar y barras |
| Superficie secundaria | `surfaceSecondary` | `#F1F5F9` | Elementos secundarios |

### 4.4 Bordes y divisores

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Borde sutil | `borderSubtle` | `#E2E8F0` | Bordes de tarjetas y separadores |
| Borde de input | `borderInput` | `#CBD5E1` | Campos de texto en reposo |

### 4.5 Texto

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Texto principal | `textPrimary` | `#172033` | Texto de alto contraste |
| Texto secundario | `textSecondary` | `#64748B` | Subtítulos |
| Texto atenuado | `textMuted` | `#94A3B8` | Placeholders |
| Etiqueta | `textLabel` | `#334155` | Etiquetas de formularios |

### 4.6 Tintas suaves (fondos de estado)

| Nombre | Variable | HEX | Uso |
|--------|----------|-----|-----|
| Azul suave | `primarySoft` | `#E8F0FE` | Fondos de acento azul |
| Cian suave | `secondarySoft` | `#E4F9FD` | Fondos de acento cian |
| Morado suave | `purpleSoft` | `#F2E9FC` | Fondos de acento morado |
| Verde suave | `successSoft` | `#E6F8EE` | Fondos de estado exitoso |
| Ámbar suave | `warningSoft` | `#FDF1DC` | Fondos de advertencia |
| Rojo suave | `errorSoft` | `#FCE7EB` | Fondos de error (`errorContainer` en `ColorScheme`) |

### 4.7 Gradientes

| Nombre | Variable | Colores | Uso |
|--------|----------|---------|-----|
| Gradiente principal | `primaryGradient` | `#2563EB` → `#06CFE8` | Gradiente característico StockMind (azul a cian) |
| Gradiente de marca / IA | `brandGradient` | `#2563EB` → `#9B4DE8` | Identidad / IA (azul a morado) |
| Fondo de autenticación | `authBackgroundGradient` | `#EAF1FE` → `#E6FAFD` | Fondo tenue para pantallas de login/registro |

---

## 5. Estructura de Carpetas

```text
lib/
├── config/                     # Configuración global y estilos centralizados
│   ├── app_config.dart         # Parámetros de entorno y ejecución
│   ├── constants.dart          # Constantes globales y placeholders de backend
│   └── theme.dart              # ARCHIVO ÚNICO de temas, colores y componentes UI
│
├── models/                     # Entidades de dominio y contratos de datos
│   ├── appointment_model.dart  # Citas médicas (tabla citas)
│   ├── archivo_consulta_model.dart # Archivos adjuntos a una consulta
│   ├── consulta_model.dart     # Controles obstétricos (tabla consultas)
│   ├── consulta_sintoma_model.dart # Síntomas por consulta
│   ├── contacto_emergencia_model.dart # Contacto de emergencia del paciente
│   ├── enums.dart              # Enumeradores (UserRole, MovementType, AppointmentStatus)
│   ├── medicine_model.dart     # Medicamentos e inventario (Módulo futuro)
│   ├── patient_model.dart      # Expedientes de pacientes (tabla pacientes)
│   └── user_model.dart         # Cuentas de usuario y asignación de rol
│
├── services/                   # Fuentes de datos y clientes externos
│   ├── auth_service.dart       # Autenticación con Supabase Auth
│   ├── storage_service.dart    # Persistencia local (placeholder)
│   └── supabase_service.dart   # Datos clínicos reales (pacientes, citas, consultas)
│
├── repositories/               # Abstracción e intermediarios entre servicios y UI
│   ├── appointment_repository.dart # Operaciones sobre citas médicas
│   ├── auth_repository.dart        # Lógica de negocio de autenticación
│   ├── consulta_repository.dart    # Controles obstétricos de pacientes
│   ├── medicine_repository.dart    # Operaciones de catálogo y stock (placeholder)
│   └── patient_repository.dart     # Gestión de pacientes
│
├── providers/                  # Manejadores de estado (Riverpod)
│   ├── app_providers.dart      # Wiring de dependencias (services + repos)
│   ├── appointment_provider.dart # Estado de la agenda de citas
│   ├── auth_provider.dart      # Estado reactivo de sesión y usuario activo
│   ├── consulta_provider.dart  # Estado de consultas por paciente
│   ├── medicine_provider.dart  # Estado de medicamentos y catálogo
│   └── patient_provider.dart   # Estado de directorio de pacientes
│
├── screens/                    # Vistas y pantallas divididas por rol y funcionalidad
│   ├── admin/                  # Catálogo de especialidades
│   │   └── especialidades_management_screen.dart
│   ├── organization/           # Panel único de organización y administración
│   │   ├── organization_screen.dart
│   │   ├── organization_management_section.dart
│   │   └── staff_agenda_screen.dart
│   ├── auth/                   # Módulo de Autenticación (Login, Registro)
│   │   ├── login_screen.dart
│   │   └── signup_screen.dart
│   ├── clinic/                 # Módulo Clínico (Home, Pacientes, Citas, Expediente)
│   │   ├── add_patient_screen.dart
│   │   ├── appointments_screen.dart
│   │   ├── clinic_home_screen.dart
│   │   ├── patient_detail_screen.dart
│   │   └── patients_list_screen.dart
│   └── warehouse/              # Módulo de Almacén (Home, Medicamentos, Movimientos)
│       ├── add_medicine_screen.dart
│       ├── medicines_list_screen.dart
│       ├── movements_screen.dart
│       └── warehouse_home_screen.dart
│
├── widgets/                    # Componentes visuales reutilizables
│   ├── appointment_card.dart   # Tarjeta con fecha, hora y motivo de cita
│   ├── bottom_nav_bar.dart     # Barra de navegación inferior
│   ├── consulta_card.dart      # Tarjeta de consulta obstétrica
│   ├── custom_app_bar.dart     # Barra superior con título, rol y logout
│   ├── loading_placeholder.dart# Indicador visual de carga
│   ├── medicine_card.dart      # Tarjeta de medicamento con alerta de stock crítico
│   ├── organization_form_dialog.dart # Formulario compartido de organización
│   └── patient_card.dart       # Tarjeta de paciente
│
├── navigation/                 # Sistema de navegación y rutas
│   ├── app_router.dart         # Enrutador y resolución de vistas post-login según rol
│   ├── navigation_guards.dart  # Guardias de autorización de rutas
│   └── route_names.dart        # Constantes de rutas (/login, /warehouse/home, etc.)
│
├── utils/                      # Herramientas de utilidad transversal
│   ├── app_logger.dart         # Registro y formateo de logs [STOCKMIND] [LEVEL]
│   ├── extensions.dart         # Extensiones para String y DateTime
│   └── validators.dart         # Validaciones de email, password y SKU
│
└── main.dart                   # Punto de entrada de la aplicación
```

---

## 6. Roles y Permisos

El sistema contempla 3 perfiles principales:

1. **ADMIN**:
   - Acceso total y supervisión global del sistema.
   - Administración de usuarios y asignación de roles.
   - Configuración y alta de sedes clínicas.
   - Vista y control sobre los módulos de almacén y clínica.

2. **WAREHOUSE**:
   - Gestión del catálogo farmacéutico e insumos médicos.
   - Registro de existencias mínimas y detección de stock crítico.
   - Control de movimientos de inventario: entradas, salidas y ajustes manuales.

3. **CLINIC**:
   - Directorio y gestión de expedientes de pacientes.
   - Programación, seguimiento y estados de citas médicas.
   - Historial clínico y notas de consulta.

---

## 7. Status Actual (Fase 1)

### Completado (base):

- Estructura base modular y carpetas según Clean Architecture.
- Sistema de estilos y colores consolidado en un único archivo [`lib/config/theme.dart`](lib/config/theme.dart).
- Eliminación de temas duplicados en `lib/core/theme/`.
- Creación de [`rules.md`](rules.md) con directrices para IA.
- Modelos de dominio (`User`, `Medicine`, `Patient`, `Appointment`, `Consulta`, `Enums`) con aserciones y validaciones.
- Servicios de autenticación y base de datos (`SupabaseAuthService`, `SupabaseService`) conectados a Supabase cloud.
- Capa de repositorios (`AuthRepository`, `PatientRepository`, `AppointmentRepository`, `ConsultaRepository`, `MedicineRepository` placeholder).
- Manejadores de estado con Riverpod (`auth`, `patient`).
- Pantallas base con manejo de estados (`isLoading`, `errorMessage`) y widgets reutilizables.
- Sistema de rutas centralizado y guardia de navegación (`AuthGuard`).
- Documentación de cabecera estándar en cada archivo `.dart`.

### Completado (Fase 1 - Conexión a Supabase + Módulo Clínico):

- Conexión real a **Supabase cloud** (`.env` con `SUPABASE_URL` + `SUPABASE_ANON_KEY` vía `AppEnv`; `Supabase.initialize` con `publishableKey`).
- `SupabaseService` con el esquema clínico: `pacientes`, `citas` y `consultas` (+ DELETE).
- Modelos para todo el esquema clínico: `Patient`, `Appointment`, `Consulta`, `ContactoEmergencia`, `ConsultaSintoma`, `ArchivoConsulta`.
- Repositorios reales de pacientes, citas y consultas; `MedicineRepository` como placeholder (warehouse sin BD).
- Estado con **Riverpod** (`auth`, `patient`, `appointments`, `consultas`, wiring en `app_providers.dart`).
- **CRUD de pacientes**: alta (formulario), directorio con búsqueda, edición y eliminación desde el expediente.
- **Expediente** con pestañas **Información / Consultas** (crear y eliminar consultas obstétricas).
- **Agenda de citas** con calendario (`table_calendar`): marcadores por día, lista del día y alta con paciente/hora/motivo.
- Login/signup con Supabase Auth sin cambios; eliminación del stack local de migraciones/seed (`supabase/`).

### Pendiente (Fase 2):

- Servicios de `contactos_emergencia`, `consulta_sintomas` y `archivos_consulta` (+ pestaña de contacto de emergencia en el expediente).
- Módulos **warehouse** y **admin** (se completan junto a `audit_logs` y los datos de sensores).
- Integrar AuthGuard con GoRouter (redirect por rol) y pruebas automatizadas.

---

## 8. Cómo Ejecutar (Supabase Cloud)

### Etiquetas QR del almacén (MVP)

- Abrir **Almacén → Etiquetas QR**, elegir lote o estantería, seleccionar un registro y pulsar **Generar etiqueta QR**. Las ubicaciones conservan su botón de etiqueta QR; los lotes se consultan desde Etiquetas QR.
- **Leer etiqueta QR** permite activar la cámara o pegar el código completo. Un lector USB que actúe como teclado puede introducir el código y confirmar con Enter. La app valida el formato, consulta los registros disponibles y muestra sus datos; no guarda movimientos ni autorizaciones.
- Formato: `stockmind:v1:lote:<uuid>` o `stockmind:v1:estanteria:<uuid>`. La ubicación y los responsables no se codifican en la etiqueta. **Copiar código** copia el texto, no la imagen; exportación e impresión quedan fuera de esta entrega.
- Cámara: Android, iOS, macOS y web. En web requiere HTTPS o localhost y permiso del navegador. En Linux y Windows se ofrece entrada manual/USB. Se añadieron las declaraciones de permisos para Android, iOS y macOS.
- El lector usa un controlador con `autoStart: false`: inicio, pausa y cierre se ejecutan en orden. Cerrar, volver atrás o aceptar una etiqueta espera el inicio pendiente y después llama a `stop()` y `dispose()` antes de abandonar la vista. Mientras espera se muestra **Cerrando cámara…**.
- En web se selecciona temporalmente `WebBarcodeReader.zxingJs`: en `mobile_scanner` 7.4.2 el cierre de los lectores nativo/WASM deja las pistas de vídeo sin detener. El lector JS incluido llama a `reset()`, que detiene las pistas. Este lector descarga su biblioteca desde unpkg al primer uso; se podrá volver al modo automático cuando el paquete corrija la liberación de la cámara.
- Dependencias: `qr_flutter` para generación y `mobile_scanner` para lectura. Las etiquetas se reutilizan en el flujo integrado. La migración de inventario amplía `movimientos_inventario` y restringe las escrituras a operaciones atómicas autenticadas.
- Verificación aislada: `flutter test --no-pub test/inventory_qr_test.dart test/ui_usability_test.dart`. Incluye formato válido/inválido, generación, lectura manual, registros ausentes y fallos de consulta. La lectura física y los permisos deben verificarse en un dispositivo real.

### Inventario integrado

Abrir **Almacén → Recepciones** para guardar borradores, revisar requisitos y validar/ubicar. **Flujo de inventario** reúne almacenamiento, salidas, reservas, equipos, traslados, movimientos y reposición sobre una fuente común. Un traslado requiere despacho y confirmación de recepción, admite recepción parcial y conserva su historial al cancelar o resolver diferencias. El lector QR de destino se reutiliza en la preparación del traslado.

La migración aditiva está en [`database/migrations/20261011_inventory_flow.sql`](database/migrations/20261011_inventory_flow.sql). Está probada en PostgreSQL temporal y **pendiente de aplicar en Supabase**. Se requieren roles `ADMIN`/`WAREHOUSE` en `app_metadata` de Auth, administrados por servidor. Los productos/lotes heredados quedan para revisión, sin inventar cantidades ni fechas.

Diagnóstico, modelo, operaciones, autorización, pasos de migración, verificaciones y límites: [`docs/inventory-flow.md`](docs/inventory-flow.md).

> Requisitos: tener un proyecto en **Supabase cloud** con el esquema clínico creado (tablas `pacientes`, `citas`, `consultas`, etc.) y un usuario con rol `CLINIC` en `profiles`.

```bash
# 1. Configurar credenciales del proyecto cloud
cp .env.example .env   # pegar SUPABASE_URL y SUPABASE_ANON_KEY (Settings → API)

# 2. Obtener dependencias y ejecutar
flutter pub get
flutter run
```

El esquema clínico sigue administrándose en cloud. La integración de inventario incluye una migración local y pruebas aisladas bajo `database/tests`; la aplicación no inserta datos sintéticos.

## 9. Sobre el esquema de base de datos

El esquema clínico se define en cloud; el esquema actual documentado está en `db.md` y la ampliación de inventario está versionada bajo `database/migrations`. El perfil **CLINIC** solo lee/modifica las tablas clínicas (`pacientes`, `contactos_emergencia`, `consultas`, `consulta_sintomas`, `archivos_consulta`, `citas`). La auditoría de inventario utiliza `audit_logs`, relacionada con sus operaciones y movimientos. La integración física de sensores queda pendiente.

Detalles de pruebas y cambios pendientes: ver **[`FASE1.md`](FASE1.md)**

---

## 10. Próximos Pasos (Fase 2)

1. **Servicios de contactos, síntomas y archivos** de consulta (+ pestaña de contacto de emergencia en el expediente).
2. **Aplicar y validar la migración de inventario en cloud**, revisar registros heredados e integrar sensores.
3. **Navegación por rol**: integrar `AuthGuard` con GoRouter (redirect según rol).
4. **Pruebas** unitarias y de integración.

## Organización y atención

Registro, membresías por empresa/sede, invitaciones y atención clínica: [guía de despliegue, permisos y pendientes históricos](docs/organization-care.md). La migración `20261015_organization_care.sql` se prepara sin asignaciones automáticas ni eliminación de datos.
