/// ═════════════════════════════════════════════
/// FILE: route_names.dart
/// PURPOSE: Constantes centralizadas de nombres de rutas de la aplicación
/// STATUS: READY
/// NEXT PHASE: Añadir subrutas y argumentos tipados en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ ROUTE NAMES            ║
// ╚════════════════════════╝

class RouteNames {
  RouteNames._();

  // Auth Routes
  static const String LOGIN = '/login';
  static const String SIGNUP = '/signup';
  static const String onboarding = '/onboarding';

  static const String settings = '/settings';

  // Warehouse Module Routes
  static const String WAREHOUSE_HOME = '/warehouse/home';
  static const String INVENTORY_LIST = '/warehouse/inventory';
  static const String REGISTER_PRODUCT = '/warehouse/register-product';
  static const String LOTS = '/warehouse/lots';
  static const String SHELVES = '/warehouse/shelves';
  static const String INVENTORY_QR = '/warehouse/qr';
  static const String WAREHOUSE_STOCK = '/warehouse/stock';
  static const String WAREHOUSE_HISTORY = '/warehouse/history';
  static const String WAREHOUSE_REPLENISHMENT = '/warehouse/replenishment';
  static const String REGISTER_MOVEMENT = '/warehouse/register-movement';
  static const String LOTE_ENTRADA = '/warehouse/lote-entrada';
  static const String LOTE_SALIDA = '/warehouse/lote-salida';
  static const String WAREHOUSE_DETALLES = '/warehouse/detalles';
  static const String SHELF_DETAIL = '/warehouse/shelf-detail';

  // Clinic Module Routes
  static const String CLINIC_HOME = '/clinic/home';
  static const String PATIENTS_LIST = '/clinic/patients';
  static const String ADD_PATIENT = '/clinic/add-patient';
  static const String APPOINTMENTS = '/clinic/appointments';
  static const String PATIENT_DETAIL = '/clinic/patient-detail';
  static const String EMERGENCY = '/clinic/emergency';
  static const String transfers = '/clinic/transfers';
  static const String clinicalForms = '/clinic/forms';
  static const String chivoCenso = '/clinic/censo';
  static const String chivoDetalle = '/clinic/censo/paciente';
  static const String camasGestion = '/clinic/camas';

  // Cross-module: clinical supply request / warehouse dispatch
  static const String solicitarInsumo = '/clinic/solicitar-insumo';
  static const String solicitudesBodega = '/warehouse/solicitudes';

  // Admin Module Routes
  static const String ADMIN_DASHBOARD = '/admin/dashboard';
  static const String USERS_MANAGEMENT = '/admin/users';
  static const String CLINICS_MANAGEMENT = '/admin/clinics';
  static const String ESPECIALIDADES_MANAGEMENT = '/admin/especialidades';
  static const String adminConsultas = '/admin/consultas';
  static const String adminMovimientos = '/admin/movimientos';
}
