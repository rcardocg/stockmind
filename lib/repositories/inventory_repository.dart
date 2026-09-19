/// ═════════════════════════════════════════════
/// FILE: inventory_repository.dart
/// PURPOSE: Abstracción de repositorio para el catálogo de inventario (tabla inventario)
/// STATUS: READY
/// NEXT PHASE: Sync de stock derivado de lotes y filtros por categoría en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/inventory_item_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión del catálogo de productos de inventario.
class InventoryRepository {
  final SupabaseService _supabaseService;

  InventoryRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<InventoryItem>> getItems() async {
    debugPrint('[STOCKMIND] [INVENTORY_REPOSITORY] Repository.getItems() → [calling service]');
    return await _supabaseService.getInventoryItems();
  }

  Future<InventoryItem> addItem(InventoryItem item) async {
    debugPrint('[STOCKMIND] [INVENTORY_REPOSITORY] Repository.addItem(${item.sku}) → [calling service]');
    return await _supabaseService.insertInventoryItem(item);
  }

  Future<void> updateItem(InventoryItem item) async {
    debugPrint('[STOCKMIND] [INVENTORY_REPOSITORY] Repository.updateItem(${item.id}) → [calling service]');
    await _supabaseService.updateInventoryItem(item);
  }

  Future<void> deleteItem(String itemId) async {
    debugPrint('[STOCKMIND] [INVENTORY_REPOSITORY] Repository.deleteItem($itemId) → [calling service]');
    await _supabaseService.deleteInventoryItem(itemId);
  }
}
