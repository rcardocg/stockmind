/// ═════════════════════════════════════════════
/// FILE: inventory_provider.dart
/// PURPOSE: Estado reactivo del catálogo de inventario con Riverpod
/// STATUS: READY
/// NEXT PHASE: Stock derivado de lotes y filtros por categoría en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/inventory_item_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier del catálogo de productos de inventario.
class InventoryNotifier extends AsyncNotifier<List<InventoryItem>> {
  @override
  Future<List<InventoryItem>> build() {
    return ref.watch(inventoryRepositoryProvider).getItems();
  }

  /// Recarga el catálogo desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(inventoryRepositoryProvider).getItems(),
    );
  }

  /// Registra un nuevo producto y refresca el catálogo.
  /// Devuelve el producto creado (útil para enlazar un lote inicial).
  Future<InventoryItem> addItem(InventoryItem item) async {
    final created = await ref.read(inventoryRepositoryProvider).addItem(item);
    await refresh();
    return created;
  }

  /// Actualiza un producto y refresca el catálogo.
  Future<void> updateItem(InventoryItem item) async {
    await ref.read(inventoryRepositoryProvider).updateItem(item);
    await refresh();
  }

  /// Elimina un producto y refresca el catálogo.
  Future<void> deleteItem(String itemId) async {
    await ref.read(inventoryRepositoryProvider).deleteItem(itemId);
    await refresh();
  }
}

/// Lista reactiva del catálogo de inventario.
final inventoryProvider =
    AsyncNotifierProvider<InventoryNotifier, List<InventoryItem>>(
  InventoryNotifier.new,
);
