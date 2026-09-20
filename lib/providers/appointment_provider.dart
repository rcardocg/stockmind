/// ═════════════════════════════════════════════
/// FILE: appointment_provider.dart
/// PURPOSE: Estado reactivo de la agenda de citas y ciclo de atención con Riverpod
/// STATUS: READY
/// NEXT PHASE: Notificaciones de sala de espera en tiempo real
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/appointment_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier de la agenda y flujo de atención de citas médicas.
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

  /// Cambia el estado de una cita médica ('pendiente', 'triaje', 'en_atencion', 'atendida', 'cancelada').
  Future<void> cambiarEstado(
    String appointmentId,
    String nuevoEstado, {
    String? consultaId,
    String? descripcionAudit,
  }) async {
    await ref.read(appointmentRepositoryProvider).updateEstado(
      appointmentId,
      nuevoEstado,
      consultaId: consultaId,
      descripcionAudit: descripcionAudit,
    );
    await refresh();
  }

  /// Elimina una cita de la agenda.
  Future<void> deleteAppointment(String appointmentId) async {
    await ref.read(appointmentRepositoryProvider).deleteAppointment(appointmentId);
    await refresh();
  }
}

/// Agenda reactiva de citas de la clínica.
final appointmentsProvider =
    AsyncNotifierProvider<AppointmentNotifier, List<Appointment>>(
  AppointmentNotifier.new,
);