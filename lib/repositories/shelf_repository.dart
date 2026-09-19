/// ═════════════════════════════════════════════
/// FILE: shelf_repository.dart
/// PURPOSE: Abstracción de repositorio para estanterías del almacén (tabla estanterias)
/// STATUS: READY
/// NEXT PHASE: Capacidad y asignación de ubicaciones por estantería en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/shelf_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión de estanterías físicas del almacén.
class ShelfRepository {
  final SupabaseService _supabaseService;

  ShelfRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Shelf>> getShelves() async {
    debugPrint('[STOCKMIND] [SHELF_REPOSITORY] Repository.getShelves() → [calling service]');
    return await _supabaseService.getShelves();
  }

  Future<Shelf> addShelf(Shelf shelf) async {
    debugPrint('[STOCKMIND] [SHELF_REPOSITORY] Repository.addShelf(${shelf.codigo}) → [calling service]');
    return await _supabaseService.insertShelf(shelf);
  }

  Future<void> updateShelf(Shelf shelf) async {
    debugPrint('[STOCKMIND] [SHELF_REPOSITORY] Repository.updateShelf(${shelf.id}) → [calling service]');
    await _supabaseService.updateShelf(shelf);
  }

  Future<void> deleteShelf(String shelfId) async {
    debugPrint('[STOCKMIND] [SHELF_REPOSITORY] Repository.deleteShelf($shelfId) → [calling service]');
    await _supabaseService.deleteShelf(shelfId);
  }
}
