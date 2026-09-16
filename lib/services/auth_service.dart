/// ═════════════════════════════════════════════
/// FILE: auth_service.dart
/// PURPOSE: Contrato e implementación real de autenticación con Supabase Auth
/// STATUS: READY
/// NEXT PHASE: Gestión de email confirmation y reset de contraseña en Fase 3
/// ═════════════════════════════════════════════

import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import '../models/user_model.dart';
import '../utils/app_logger.dart';

// ╔════════════════════════╗
// ║ SERVICES / AUTH        ║
// ╚════════════════════════╝

/// Contrato abstracto para el servicio de autenticación.
abstract class AuthService {
  /// Inicia sesión con correo y contraseña. Retorna el usuario o null si falla.
  Future<User?> login(String email, String password);

  /// Registra un nuevo usuario en el sistema.
  Future<User?> signup(
    String email,
    String password,
    String firstName,
    String lastName,
  );

  /// Cierra la sesión activa actual.
  Future<void> logout();

  /// Obtiene la sesión o usuario actualmente autenticado.
  Future<User?> getCurrentUser();
}

/// Implementación real contra Supabase Auth.
class SupabaseAuthService implements AuthService {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<User?> login(String email, String password) async {
    AppLogger.log('AUTH_SERVICE.login($email) → signInWithPassword');
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    if (response.user == null) {
      AppLogger.warning('AUTH_SERVICE.login($email) → sin sesión');
      return null;
    }
    return _fetchProfile(response.user!.id);
  }

  @override
  Future<User?> signup(
    String email,
    String password,
    String firstName,
    String lastName,
  ) async {
    AppLogger.log('AUTH_SERVICE.signup($email) → signUp');
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'first_name': firstName, 'last_name': lastName},
    );
    final authUser = response.user;
    if (authUser == null) {
      AppLogger.warning('AUTH_SERVICE.signup($email) → sin usuario creado');
      return null;
    }

    // La fila de profiles la crea el trigger; aquí aseguramos los datos.
    await _client
        .from('profiles')
        .update({'first_name': firstName, 'last_name': lastName})
        .eq('id', authUser.id);

    return _fetchProfile(authUser.id);
  }

  @override
  Future<void> logout() async {
    AppLogger.log('AUTH_SERVICE.logout() → signOut');
    await _client.auth.signOut();
  }

  @override
  Future<User?> getCurrentUser() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      AppLogger.log('AUTH_SERVICE.getCurrentUser() → sin sesión previa');
      return null;
    }
    return _fetchProfile(session.user.id);
  }

  /// Consulta el perfil del usuario en la tabla `profiles`.
  Future<User?> _fetchProfile(String userId) async {
    AppLogger.log('AUTH_SERVICE._fetchProfile($userId)');
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) {
      AppLogger.warning('AUTH_SERVICE._fetchProfile($userId) → perfil no encontrado');
      return null;
    }
    return User.fromJson(row);
  }
}