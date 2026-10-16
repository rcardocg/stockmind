/// ═════════════════════════════════════════════
/// FILE: app_providers.dart
/// PURPOSE: Wiring de dependencias (services + repositories) con Riverpod
/// STATUS: READY
/// NEXT PHASE: Añadir repositorios de inventario vinculados con clínica
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import '../services/development_data_service.dart';
import 'development_provider.dart';

import '../repositories/appointment_repository.dart';
import '../repositories/auth_repository.dart';
import '../repositories/consulta_repository.dart';
import '../repositories/especialidad_repository.dart';
import '../repositories/inventory_repository.dart';
import '../repositories/lot_repository.dart';
import '../repositories/patient_repository.dart';
import '../repositories/shelf_repository.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import '../repositories/organization_repository.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// Cliente Supabase (instancia única global).
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  ref.watch(organizationContextProvider);
  if (kDebugMode && ref.watch(developmentRoleProvider) != null)
    return DevelopmentDataService();
  return SupabaseService();
});

/// Servicio de autenticación real contra Supabase Auth.
final authServiceProvider = Provider<AuthService>((ref) {
  return SupabaseAuthService();
});

/// Repositorios (abstracción sobre los servicios).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(authService: ref.watch(authServiceProvider));
});

/// Repositorio de especialidades clínicas.
final especialidadRepositoryProvider = Provider<EspecialidadRepository>((ref) {
  return EspecialidadRepository(
    supabaseService: ref.watch(supabaseServiceProvider),
  );
});

/// Repositorio del catálogo de inventario (warehouse).
final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(
    supabaseService: ref.watch(supabaseServiceProvider),
  );
});

final shelfRepositoryProvider = Provider<ShelfRepository>((ref) {
  return ShelfRepository(supabaseService: ref.watch(supabaseServiceProvider));
});

final lotRepositoryProvider = Provider<LotRepository>((ref) {
  return LotRepository(supabaseService: ref.watch(supabaseServiceProvider));
});

final patientRepositoryProvider = Provider<PatientRepository>((ref) {
  return PatientRepository(supabaseService: ref.watch(supabaseServiceProvider));
});

final appointmentRepositoryProvider = Provider<AppointmentRepository>((ref) {
  return AppointmentRepository(
    supabaseService: ref.watch(supabaseServiceProvider),
  );
});

final consultaRepositoryProvider = Provider<ConsultaRepository>((ref) {
  return ConsultaRepository(
    supabaseService: ref.watch(supabaseServiceProvider),
  );
});
