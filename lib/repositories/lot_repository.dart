/// ═════════════════════════════════════════════
/// FILE: lot_repository.dart
/// PURPOSE: Abstracción de repositorio para lotes de productos (tabla lotes)
/// STATUS: READY
/// NEXT PHASE: Filtros por vencimiento y estantería en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/product_lot_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión de lotes de productos del almacén.
class LotRepository {
  final SupabaseService _supabaseService;

  LotRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<ProductLot>> getLots() async {
    debugPrint('[STOCKMIND] [LOT_REPOSITORY] Repository.getLots() → [calling service]');
    return await _supabaseService.getLots();
  }

  Future<ProductLot> addLot(ProductLot lot) async {
    debugPrint('[STOCKMIND] [LOT_REPOSITORY] Repository.addLot(${lot.numeroLote}) → [calling service]');
    return await _supabaseService.insertLot(lot);
  }

  Future<void> updateLot(ProductLot lot) async {
    debugPrint('[STOCKMIND] [LOT_REPOSITORY] Repository.updateLot(${lot.id}) → [calling service]');
    await _supabaseService.updateLot(lot);
  }

  Future<void> deleteLot(String lotId) async {
    debugPrint('[STOCKMIND] [LOT_REPOSITORY] Repository.deleteLot($lotId) → [calling service]');
    await _supabaseService.deleteLot(lotId);
  }
}
