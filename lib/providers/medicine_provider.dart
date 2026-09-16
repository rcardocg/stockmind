/// ═════════════════════════════════════════════
/// FILE: medicine_provider.dart
/// PURPOSE: Estado reactivo del inventario de medicamentos con Riverpod
/// STATUS: READY
/// NEXT PHASE: Caché, búsqueda y filtros por categoría en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/medicine_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier del catálogo de medicamentos. Se autogestiona al ser watch'eado.
class MedicineNotifier extends AsyncNotifier<List<Medicine>> {
  @override
  Future<List<Medicine>> build() {
    return ref.watch(medicineRepositoryProvider).getMedicines();
  }

  /// Recarga el catálogo desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(medicineRepositoryProvider).getMedicines(),
    );
  }
}

/// Lista reactiva de medicamentos (marca error en .hasError).
final medicinesProvider =
    AsyncNotifierProvider<MedicineNotifier, List<Medicine>>(
  MedicineNotifier.new,
);