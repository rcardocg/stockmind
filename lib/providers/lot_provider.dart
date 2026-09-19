/// ═════════════════════════════════════════════
/// FILE: lot_provider.dart
/// PURPOSE: Estado reactivo de los lotes de inventario con Riverpod
/// STATUS: READY
/// NEXT PHASE: Filtros por vencimiento y estantería en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/product_lot_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier de los lotes de productos del almacén.
class LotNotifier extends AsyncNotifier<List<ProductLot>> {
  @override
  Future<List<ProductLot>> build() {
    return ref.watch(lotRepositoryProvider).getLots();
  }

  /// Recarga los lotes desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(lotRepositoryProvider).getLots(),
    );
  }

  /// Registra un nuevo lote y refresca la lista.
  Future<void> addLot(ProductLot lot) async {
    await ref.read(lotRepositoryProvider).addLot(lot);
    await refresh();
  }

  /// Actualiza un lote y refresca la lista.
  Future<void> updateLot(ProductLot lot) async {
    await ref.read(lotRepositoryProvider).updateLot(lot);
    await refresh();
  }

  /// Elimina un lote y refresca la lista.
  Future<void> deleteLot(String lotId) async {
    await ref.read(lotRepositoryProvider).deleteLot(lotId);
    await refresh();
  }
}

/// Lista reactiva de lotes del almacén.
final lotsProvider =
    AsyncNotifierProvider<LotNotifier, List<ProductLot>>(
  LotNotifier.new,
);
