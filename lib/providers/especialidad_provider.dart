/// ═════════════════════════════════════════════
/// FILE: especialidad_provider.dart
/// PURPOSE: Estado reactivo del catálogo de especialidades con Riverpod
/// STATUS: READY
/// NEXT PHASE: Filtrado dinámico por permisos en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/especialidad_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// Provider asíncrono para obtener las especialidades médicas.
final especialidadesProvider = FutureProvider<List<Especialidad>>((ref) async {
  return ref.watch(especialidadRepositoryProvider).getEspecialidades();
});
