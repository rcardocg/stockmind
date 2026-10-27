/// ═════════════════════════════════════════════
/// FILE: auth_provider.dart
/// PURPOSE: Estado global de autenticación con Riverpod (usuario activo + sesión)
/// STATUS: READY
/// NEXT PHASE: Escucha activa de onAuthStateChange en Fase 3
/// ═════════════════════════════════════════════

import '../repositories/simple_warehouse_repository.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import 'development_provider.dart';
import 'inventory_flow_provider.dart';

import '../models/enums.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';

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
    if (ref.read(developmentRoleProvider) != null) {
      ref.invalidate(pendingInventoryCommandProvider);
      ref.read(developmentRoleProvider.notifier).state = null;
      state = await _authRepository.getCurrentUser();
      return;
    }
    await _authRepository.logout();
    state = null;
  }

  /// DEV LOGIN: temporary visual access requested while real setup is in progress.
  Future<void> loginAsDev(UserRole role) async {
    if (!kDebugMode) throw StateError('Acceso de desarrollo no disponible');
    if (ref.read(developmentRoleProvider) == null &&
        (ref.read(pendingInventoryCommandProvider) != null ||
            ref.read(pendingSimpleWarehouseProvider) != null)) {
      throw StateError(
        'Resuelve la operación de inventario pendiente antes de cambiar de perfil.',
      );
    }
    ref.invalidate(pendingInventoryCommandProvider);
    ref.read(developmentRoleProvider.notifier).state = role;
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
    if (ref.read(developmentRoleProvider) != null) return;
    final user = await _authRepository.getCurrentUser();
    if (ref.read(developmentRoleProvider) == null) state = user;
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
