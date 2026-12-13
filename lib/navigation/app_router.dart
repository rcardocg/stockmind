/// ═════════════════════════════════════════════
/// FILE: app_router.dart
/// PURPOSE: Configuración central del enrutador de la aplicación y navegación por rol
/// STATUS: READY
/// NEXT PHASE: Migrar a GoRouter o rutas dinámicas protegidas por role en Fase 3
/// ═════════════════════════════════════════════

import '../screens/clinic/solicitar_insumo_screen.dart';
import '../screens/warehouse/solicitudes_screen.dart';
import '../screens/warehouse/simple_warehouse_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/clinic/camas_screen.dart';
import '../screens/clinic/referrals_screen.dart';
import '../screens/clinic/chivo_screen.dart';
import '../screens/clinic/chivo_patient_screen.dart';
import '../models/chivo_model.dart';
import '../screens/organization/organization_forms_screen.dart';
import '../screens/auth/onboarding_screen.dart';

import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/especialidad_tipo.dart';
import '../models/patient_model.dart';
import '../screens/organization/organization_screen.dart';
import '../screens/admin/admin_consultas_screen.dart';
import '../screens/admin/admin_movimientos_screen.dart';
import '../screens/admin/especialidades_management_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/clinic/add_patient_screen.dart';
import '../screens/clinic/appointments_screen.dart';
import '../screens/clinic/clinic_home_screen.dart';
import '../screens/clinic/emergency_screen.dart';
import '../screens/clinic/patient_detail_screen.dart';
import '../screens/clinic/patients_list_screen.dart';
import '../screens/warehouse/inventory_list_screen.dart';
import '../screens/warehouse/inventory_qr_screen.dart';
import '../screens/warehouse/inventory_flow_screen.dart';
import '../screens/warehouse/register_product_screen.dart';
import '../screens/warehouse/lote_entrada_screen.dart';
import '../screens/warehouse/lote_salida_screen.dart';
import '../screens/warehouse/detalles_screen.dart';
import '../models/shelf_model.dart';
import '../screens/warehouse/shelf_detail_screen.dart';
import '../screens/warehouse/shelves_screen.dart';
import '../screens/warehouse/warehouse_home_screen.dart';
import 'route_names.dart';
import '../repositories/organization_repository.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

// ╔════════════════════════╗
// ║ ROUTER CONFIG          ║
// ╚════════════════════════╝

class AppRouter {
  AppRouter._();

  /// Retorna la ruta inicial post-login según el rol del usuario
  static String getHomeRouteForRole(UserRole role) {
    switch (role) {
      case UserRole.UNASSIGNED:
        return RouteNames.LOGIN;
      case UserRole.ADMIN:
        return RouteNames.ADMIN_DASHBOARD;
      case UserRole.WAREHOUSE:
        return RouteNames.WAREHOUSE_HOME;
      case UserRole.CLINIC:
        return RouteNames.CLINIC_HOME;
    }
  }

  /// Mapa de rutas de la aplicación
  static Map<String, WidgetBuilder> get routes => _routes.map(
    (name, builder) => MapEntry(name, (context) {
      // Presentation preferences do not require a session or module permission.
      if (name == RouteNames.LOGIN ||
          name == RouteNames.SIGNUP ||
          name == RouteNames.settings)
        return builder(context);
      // Require a valid session for all non-auth routes.
      if (Supabase.instance.client.auth.currentSession == null ||
          Supabase.instance.client.auth.currentUser?.appMetadata['must_change_password'] ==
              true)
        return const LoginScreen();
      // Onboarding requires a session but not an org context.
      if (name == RouteNames.onboarding) return builder(context);
      final ctx = OrganizationRepository.current;
      if (ctx == null) {
        // Session valid but no org selected yet — send to OrganizationScreen.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            RouteNames.LOGIN,
            (_) => false,
          );
        });
        return const SizedBox.shrink();
      }
      final organizationRoute = name.startsWith('/admin/');
      final allowed = organizationRoute
          ? ctx.administrador
          : name.startsWith('/clinic/')
          ? (ctx.medico || ctx.agenda) && ctx.clinicaDisponible
          : name.startsWith('/warehouse/')
          ? ctx.warehouse
          : false;
      if (!allowed)
        return const Scaffold(
          body: Center(
            child: Text('Acceso no autorizado. Regrese a Mi organización.'),
          ),
        );
      if (name == RouteNames.solicitarInsumo &&
          !ctx.medico &&
          !ctx.administrador) {
        return const Scaffold(
          body: Center(child: Text('Solo médicos pueden solicitar insumos.')),
        );
      }
      if (ctx.consultaOnly &&
          name.startsWith('/warehouse/') &&
          name != RouteNames.INVENTORY_QR &&
          name != RouteNames.WAREHOUSE_HOME &&
          name != RouteNames.LOTE_ENTRADA &&
          name != RouteNames.LOTE_SALIDA &&
          name != RouteNames.WAREHOUSE_DETALLES) {
        return SimpleWarehouseScreen(
          initialTab: switch (name) {
            RouteNames.LOTS ||
            RouteNames.SHELVES ||
            RouteNames.WAREHOUSE_STOCK => 1,
            RouteNames.WAREHOUSE_HISTORY || RouteNames.REGISTER_MOVEMENT => 2,
            _ => 0,
          },
        );
      }
      return builder(context);
    }),
  );

  static Map<String, WidgetBuilder> get _routes => {
    // Auth
    RouteNames.LOGIN: (context) => const LoginScreen(),
    RouteNames.SIGNUP: (context) => const SignupScreen(),
    RouteNames.onboarding: (context) => const OnboardingScreen(),
    RouteNames.settings: (context) => const SettingsScreen(),

    // Warehouse
    RouteNames.WAREHOUSE_HOME: (context) => const WarehouseHomeScreen(),
    RouteNames.INVENTORY_LIST: (context) => const InventoryListScreen(),
    RouteNames.REGISTER_PRODUCT: (context) => const RegisterProductScreen(),
    RouteNames.LOTS: (context) => const InventoryFlowScreen(),
    RouteNames.WAREHOUSE_STOCK: (context) =>
        const InventoryFlowScreen(initialTab: 1),
    RouteNames.WAREHOUSE_HISTORY: (context) =>
        const InventoryFlowScreen(initialTab: 3),
    RouteNames.WAREHOUSE_REPLENISHMENT: (context) =>
        const InventoryFlowScreen(initialTab: 4),
    RouteNames.SHELVES: (context) => const ShelvesScreen(),
    RouteNames.SHELF_DETAIL: (context) {
      final shelf = ModalRoute.of(context)?.settings.arguments as Shelf?;
      return ShelfDetailScreen(shelf: shelf);
    },
    RouteNames.INVENTORY_QR: (context) => const InventoryQrScreen(),
    RouteNames.REGISTER_MOVEMENT: (context) =>
        const InventoryFlowScreen(initialTab: 2),
    RouteNames.LOTE_ENTRADA: (context) => const LoteEntradaScreen(),
    RouteNames.LOTE_SALIDA: (context) => const LoteSalidaScreen(),
    RouteNames.WAREHOUSE_DETALLES: (context) => const DetallesScreen(),

    // Cross-module: clinical supply requests
    RouteNames.solicitarInsumo: (context) => const SolicitarInsumoScreen(),
    RouteNames.solicitudesBodega: (context) => const SolicitudesScreen(),

    // Clinic (con scope temporal por especialidad vía arguments)
    RouteNames.transfers: (context) => const ReferralsScreen(),
    RouteNames.camasGestion: (context) => const CamasScreen(),
    RouteNames.chivoCenso: (context) => const ChivoScreen(),
    RouteNames.chivoDetalle: (context) {
      final h = ModalRoute.of(context)!.settings.arguments as Hospitalizacion;
      return ChivoPatientScreen(hospitalizacion: h);
    },
    RouteNames.clinicalForms: (context) => OrganizationFormsScreen(
      empresaId: OrganizationRepository.context.empresaId,
      sucursalId: OrganizationRepository.context.sucursalId,
    ),
    RouteNames.CLINIC_HOME: (context) => ClinicHomeScreen(
      scopeInicial: ClinicScope.fromArg(
        ModalRoute.of(context)?.settings.arguments,
      ),
    ),
    RouteNames.PATIENTS_LIST: (context) => PatientsListScreen(
      scopeInicial: ClinicScope.fromArg(
        ModalRoute.of(context)?.settings.arguments,
      ),
    ),
    RouteNames.ADD_PATIENT: (context) => const AddPatientScreen(),
    RouteNames.APPOINTMENTS: (context) => AppointmentsScreen(
      scopeInicial: ClinicScope.fromArg(
        ModalRoute.of(context)?.settings.arguments,
      ),
    ),
    RouteNames.EMERGENCY: (context) => EmergencyScreen(
      scopeInicial: ClinicScope.fromArg(
        ModalRoute.of(context)?.settings.arguments,
      ),
    ),
    RouteNames.PATIENT_DETAIL: (context) {
      final args = ModalRoute.of(context)!.settings.arguments;
      if (args is Map && args['patient'] is Patient) {
        return PatientDetailScreen(
          patient: args['patient'] as Patient,
          scopeInicial: ClinicScope.fromArg(args),
        );
      }
      return PatientDetailScreen(patient: args as Patient);
    },

    // Admin
    RouteNames.ADMIN_DASHBOARD: (context) => const OrganizationScreen(),
    RouteNames.USERS_MANAGEMENT: (context) => const OrganizationScreen(),
    RouteNames.CLINICS_MANAGEMENT: (context) => const OrganizationScreen(),
    RouteNames.ESPECIALIDADES_MANAGEMENT: (context) =>
        const EspecialidadesManagementScreen(),
    RouteNames.adminConsultas: (context) => const AdminConsultasScreen(),
    RouteNames.adminMovimientos: (context) => const AdminMovimientosScreen(),
  };
}
