/// ═════════════════════════════════════════════
/// FILE: auth_provider.dart
/// PURPOSE: Estado global de autenticación con Riverpod (usuario activo + sesión)
/// STATUS: READY
/// NEXT PHASE: Escucha activa de onAuthStateChange en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';
import '../utils/app_logger.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// Notifier global de sesión. State = usuario autenticado o null.
class AuthNotifier extends Notifier<User?> {
  @override
  User? build() => null;

  AuthRepository get _authRepository => ref.read(authRepositoryProvider);

  /// Inicia sesión con credenciales reales de Supabase Auth.
  /// Retorna true si la autenticación fue exitosa.
  Future<bool> login(String email, String password) async {
    final user = await _authRepository.login(email, password);
    state = user;
    return user != null;
  }

  /// Registra un nuevo usuario y deja la sesión activa.
  Future<bool> signup(
    String email,
    String password,
    String firstName,
    String lastName,
  ) async {
    final user = await _authRepository.signup(
      email,
      password,
      firstName,
      lastName,
    );
    state = user;
    return user != null;
  }

  /// Cierra la sesión activa en Supabase Auth.
  Future<void> logout() async {
    await _authRepository.logout();
    state = null;
  }

  /// ╔═══════════════════════════════════════════╗
  /// ║ DEV LOGIN · NO TOCAR                      ║
  /// ╚═══════════════════════════════════════════╝
  /// NO TOCAR: acceso de desarrollo sin Supabase Auth.
  /// Entra directamente con el rol indicado (no consulta la BD).
  /// Eliminar solo cuando existan usuarios reales para iniciar sesión.
  Future<void> loginAsDev(UserRole role) async {
    AppLogger.warning(
      'AUTH_PROVIDER.loginAsDev(${role.name}) → sesión local de desarrollo (sin Supabase)',
    );
    state = User(
      id: 'dev-${role.name.toLowerCase()}',
      email: '${role.name.toLowerCase()}@local.dev',
      firstName: role.name,
      lastName: 'Local (dev)',
      role: role,
    );
  }

  /// Restaura la sesión guardada al arrancar la aplicación.
  Future<void> loadCurrentUser() async {
    state = await _authRepository.getCurrentUser();
  }
}

/// Proveedor principal del estado de autenticación.
final authProvider = NotifierProvider<AuthNotifier, User?>(AuthNotifier.new);

/// Indica si hay una sesión activa.
final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authProvider) != null;
});

/// Rol del usuario autenticado (útil para guards de navegación).
final currentRoleProvider = Provider<UserRole?>((ref) {
  return ref.watch(authProvider)?.role;
});