/// ═════════════════════════════════════════════
/// FILE: inventory_flow_provider.dart
/// PURPOSE: Consultas compartidas del flujo de inventario.
/// STATUS: READY
/// NEXT PHASE: Paginación del historial al aumentar el volumen.
/// ═════════════════════════════════════════════
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/inventory_flow_repository.dart';
import '../models/inventory_qr.dart';
import '../repositories/organization_repository.dart';
import 'inventory_provider.dart';
import 'shelf_provider.dart';
import 'lot_provider.dart';

// ╔════════════════════════╗
// ║ PROVIDERS              ║
// ╚════════════════════════╝
final inventoryConsultationOnlyProvider = Provider<bool>((ref) {
  return ref.watch(organizationContextProvider)?.consultaOnly == true;
});

final inventoryFlowRepositoryProvider = Provider<InventoryFlowRepository>((
  ref,
) {
  ref.watch(organizationContextProvider);
  return InventoryFlowRepository();
});
final inventoryQrTypesProvider = FutureProvider<Set<InventoryQrType>>((ref) {
  return ref.watch(inventoryFlowRepositoryProvider).qrTypes();
});

final inventoryFlowRowsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, table) {
      ref.watch(inventoryProvider);
      ref.watch(shelvesProvider);
      ref.watch(lotsProvider);
      return ref.watch(inventoryFlowRepositoryProvider).rows(table);
    });

/// Command survives navigation until its outcome is known.
typedef InventoryCommand = ({
  String id,
  String action,
  Map<String, dynamic> data,
});
final pendingInventoryCommandProvider = StateProvider<InventoryCommand?>(
  (ref) => null,
);
