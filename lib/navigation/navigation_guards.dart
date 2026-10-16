/// ═════════════════════════════════════════════
/// FILE: navigation_guards.dart
/// PURPOSE: Guardias de navegación para protección de rutas según rol y sesión
/// STATUS: READY
/// NEXT PHASE: Integrar con GoRouter como redirect en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';

import '../models/enums.dart';

// ╔════════════════════════╗
// ║ NAVIGATION GUARDS      ║
// ╚════════════════════════╝

/// Controla el acceso a rutas protegidas según el rol del usuario.
class AuthGuard {
  /// Valida si el rol actual puede acceder a la ruta especificada.
  ///
  /// Reglas:
  /// - ADMIN: organización; los expedientes requieren membresía médica.
  /// - WAREHOUSE: solo rutas que inician con /warehouse.
  /// - CLINIC: solo rutas que inician con /clinic.
  /// - Sin sesión (null): solo rutas de auth (/login, /signup).
  static bool canNavigate(String route, UserRole? userRole) {
    debugPrint(
      '[STOCKMIND] [AUTH_GUARD] Validando acceso a $route con rol: ${userRole?.name ?? 'SIN_ROL'}',
    );

    if (userRole == null) {
      return route == '/login' || route == '/signup';
    }

    switch (userRole) {
      case UserRole.UNASSIGNED:
      case UserRole.ADMIN:
        return route == '/login' || route == '/signup';
      case UserRole.WAREHOUSE:
        return route.contains('/warehouse');
      case UserRole.CLINIC:
        return route.contains('/clinic');
    }
  }
}
