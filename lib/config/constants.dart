/// ═════════════════════════════════════════════
/// FILE: constants.dart
/// PURPOSE: Constantes globales del sistema StockMind
/// STATUS: READY
/// NEXT PHASE: Ampliar constantes del módulo admin/warehouse en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ CONFIG / CONSTANTS     ║
// ╚════════════════════════╝

class AppConstants {
  AppConstants._();

  static const String APP_NAME = 'StockMind';
  static const String APP_VERSION = '1.0.0 (Fase 1 - Clean Arch)';
  static const int SOCKET_TIMEOUT = 30000; // milisegundos

  // Roles de usuario como constantes de referencia
  static const String ROLE_ADMIN = 'ADMIN';
  static const String ROLE_WAREHOUSE = 'WAREHOUSE';
  static const String ROLE_CLINIC = 'CLINIC';

  // NOTE: Las credenciales reales de Supabase (URL + anon key) se cargan
  // desde el archivo .env a través de lib/config/app_env.dart (AppEnv).
}
