/// ═════════════════════════════════════════════
/// FILE: patient_provider.dart
/// PURPOSE: Estado reactivo del directorio de pacientes con Riverpod
/// STATUS: READY
/// NEXT PHASE: Búsqueda y filtros de expediente en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/patient_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier del directorio de pacientes de la clínica.
class PatientNotifier extends AsyncNotifier<List<Patient>> {
  @override
  Future<List<Patient>> build() {
    return ref.watch(patientRepositoryProvider).getPatients();
  }

  /// Recarga el directorio desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(patientRepositoryProvider).getPatients(),
    );
  }

  /// Registra un nuevo paciente y refresca el directorio.
  Future<void> addPatient(Patient patient) async {
    await ref.read(patientRepositoryProvider).addPatient(patient);
    await refresh();
  }

  /// Actualiza un paciente y refresca el directorio.
  Future<void> updatePatient(Patient patient) async {
    await ref.read(patientRepositoryProvider).updatePatient(patient);
    await refresh();
  }

  /// Elimina un paciente y refresca el directorio.
  Future<void> deletePatient(String patientId) async {
    await ref.read(patientRepositoryProvider).deletePatient(patientId);
    await refresh();
  }
}

/// Lista reactiva de pacientes de la clínica actual.
final patientsProvider =
    AsyncNotifierProvider<PatientNotifier, List<Patient>>(
  PatientNotifier.new,
);