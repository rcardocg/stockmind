/// ═════════════════════════════════════════════
/// FILE: consulta_provider.dart
/// PURPOSE: Estado reactivo de las consultas de un paciente (tabla public.consultas)
/// STATUS: READY
/// NEXT PHASE: Insumos y medicamentos asignados por consulta en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/consulta_model.dart';
import 'app_providers.dart';
import 'appointment_provider.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier (familia por paciente) de las consultas clínicas.
class ConsultaNotifier extends FamilyAsyncNotifier<List<Consulta>, String> {
  @override
  Future<List<Consulta>> build(String arg) {
    return ref.watch(consultaRepositoryProvider).getConsultas(arg);
  }

  /// Recarga las consultas del paciente desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(consultaRepositoryProvider).getConsultas(arg),
    );
  }

  /// Registra una nueva consulta (originada de cita o emergencia) y refresca la lista.
  Future<Consulta> addConsulta(Consulta consulta, {String? citaOrigenId}) async {
    final created = await ref
        .read(consultaRepositoryProvider)
        .addConsulta(consulta, citaOrigenId: citaOrigenId);
    await refresh();

    // Si provenía de una cita, actualizamos el provider de citas para reflejar la relación
    if (citaOrigenId != null && citaOrigenId.isNotEmpty) {
      ref.read(appointmentsProvider.notifier).refresh();
    }
    return created;
  }

  /// Actualiza una consulta existente y refresca la lista.
  Future<void> updateConsulta(Consulta consulta) async {
    await ref.read(consultaRepositoryProvider).updateConsulta(consulta);
    await refresh();
  }

  /// Elimina una consulta y refresca la lista.
  Future<void> deleteConsulta(String consultaId) async {
    await ref.read(consultaRepositoryProvider).deleteConsulta(consultaId);
    await refresh();
  }
}

/// Consultas reactivas por paciente.
final consultasProvider =
    AsyncNotifierProvider.family<ConsultaNotifier, List<Consulta>, String>(
  ConsultaNotifier.new,
);

/// Consultas reactivas por especialidad (FK especialidad_id).
/// Cada módulo (gine/emer) solo ve lo suyo.
final consultasPorEspecialidadProvider =
    FutureProvider.family<List<Consulta>, String>((ref, especialidadId) async {
  return ref.watch(consultaRepositoryProvider).getConsultasByEspecialidad(especialidadId);
});
