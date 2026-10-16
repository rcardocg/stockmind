/// ═════════════════════════════════════════════
/// FILE: app_env.dart
/// PURPOSE: Carga de variables de entorno de Supabase (URL y anon key) desde .env
/// STATUS: READY
/// NEXT PHASE: Soporte de flavors (dev/staging/prod) en Fase 3
/// ═════════════════════════════════════════════

import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../utils/app_logger.dart';

// ╔════════════════════════╗
// ║ CONFIG / ENV           ║
// ╚════════════════════════╝

/// Variables de entorno usadas para inicializar Supabase.
class AppEnv {
  AppEnv._();

  static String supabaseUrl = 'https://<ref>.supabase.co';
  static String supabaseAnonKey = '';

  /// Carga el archivo `.env` (si existe) y sobrescribe los defaults.
  static Future<void> load() async {
    try {
      await dotenv.load();
    } catch (_) {
      // Sin archivo .env: se mantienen los valores por defecto.
    }

    final url = dotenv.maybeGet('SUPABASE_URL');
    final anonKey = dotenv.maybeGet('SUPABASE_ANON_KEY');

    if (url != null && url.isNotEmpty) supabaseUrl = url;
    if (anonKey != null && anonKey.isNotEmpty) supabaseAnonKey = anonKey;

    if (supabaseAnonKey.startsWith('sb_secret_'))
      throw StateError('Flutter requiere una clave pública');
    final parts = supabaseAnonKey.split('.');
    if (parts.length == 3) {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is Map && payload['role'] == 'service_role')
        throw StateError('No incluya service_role en Flutter');
    }
    _validate();
  }

  /// Advertencia si quedan placeholders/valores vacíos (credenciales reales en .env).
  static void _validate() {
    if (supabaseUrl.isEmpty ||
        supabaseUrl.contains('<ref>') ||
        supabaseAnonKey.isEmpty ||
        supabaseAnonKey.contains('tu_anon_key')) {
      AppLogger.warning(
        'APP_ENV: SUPABASE_URL o SUPABASE_ANON_KEY tienen placeholders. '
        'Edita .env con las credenciales reales de tu proyecto Supabase.',
      );
    }
  }
}
