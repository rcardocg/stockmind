/// ═════════════════════════════════════════════
/// FILE: consulta_provider.dart
/// PURPOSE: Estado reactivo de las consultas de un paciente (tabla consultas)
/// STATUS: READY
/// NEXT PHASE: contacto de emergencia y síntomas de la consulta en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/consulta_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier (familia por paciente) de las consultas obstétricas.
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

  /// Registra una nueva consulta y refresca la lista.
  Future<void> addConsulta(Consulta consulta) async {
    await ref.read(consultaRepositoryProvider).addConsulta(consulta);
    await refresh();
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
