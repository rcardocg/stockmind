/// ═════════════════════════════════════════════
/// FILE: appointment_provider.dart
/// PURPOSE: Estado reactivo de la agenda de citas (tabla citas) con Riverpod
/// STATUS: READY
/// NEXT PHASE: Filtros por deashboard del día en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/appointment_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier de la agenda de citas de la clínica.
class AppointmentNotifier extends AsyncNotifier<List<Appointment>> {
  @override
  Future<List<Appointment>> build() {
    return ref.watch(appointmentRepositoryProvider).getAppointments();
  }

  /// Recarga la agenda desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(appointmentRepositoryProvider).getAppointments(),
    );
  }

  /// Registra una nueva cita y refresca la agenda.
  Future<void> addAppointment(Appointment appointment) async {
    await ref.read(appointmentRepositoryProvider).addAppointment(appointment);
    await refresh();
  }
}

/// Agenda reactiva de citas de la clínica.
final appointmentsProvider =
    AsyncNotifierProvider<AppointmentNotifier, List<Appointment>>(
  AppointmentNotifier.new,
);