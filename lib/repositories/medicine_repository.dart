/// ═════════════════════════════════════════════
/// FILE: medicine_repository.dart
/// PURPOSE: Abstracción de repositorio para gestión de medicamentos e inventario
/// STATUS: PLACEHOLDER
/// NEXT PHASE: Backend de warehouse (medicines + sensores) según Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/medicine_model.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para operaciones de inventario de medicamentos.
/// PLACEHOLDER: el esquema clínico actual no incluye la tabla medicines;
/// se completará junto con el módulo warehouse.
class MedicineRepository {
  /// Catálogo completo de medicamentos (placeholder vacío).
  Future<List<Medicine>> getMedicines() async {
    debugPrint('[STOCKMIND] [MEDICINE_REPOSITORY] Repository.getMedicines() → PLACEHOLDER (sin conexión a BD)');
    return [];
  }

  /// Registra un nuevo medicamento en el inventario (placeholder sin efecto).
  Future<void> addMedicine(Medicine medicine) async {
    debugPrint('[STOCKMIND] [MEDICINE_REPOSITORY] Repository.addMedicine(${medicine.sku}) → PLACEHOLDER (sin conexión a BD)');
  }

  /// Actualiza las existencias de un medicamento (placeholder sin efecto).
  Future<void> updateStock(String id, int newStock) async {
    debugPrint('[STOCKMIND] [MEDICINE_REPOSITORY] Repository.updateStock($id, $newStock) → PLACEHOLDER (sin conexión a BD)');
  }
}