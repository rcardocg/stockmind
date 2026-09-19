/// ═════════════════════════════════════════════
/// FILE: inventory_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda del catálogo de inventario del almacén
/// STATUS: READY
/// NEXT PHASE: Filtros por categoría y acciones editar/despachar en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/inventory_item_model.dart';
import '../../models/product_lot_model.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/inventory_card.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class InventoryListScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: InventoryListScreen
  /// PURPOSE: Listado y búsqueda de productos de inventario
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const InventoryListScreen({super.key});

  @override
  ConsumerState<InventoryListScreen> createState() =>
      _InventoryListScreenState();
}

class _InventoryListScreenState extends ConsumerState<InventoryListScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  String _query = '';

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final inventoryAsync = ref.watch(inventoryProvider);
    final lotsAsync = ref.watch(lotsProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Catálogo de Inventario',
        role: UserRole.WAREHOUSE,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () =>
            Navigator.pushNamed(context, RouteNames.REGISTER_PRODUCT),
        tooltip: 'Registrar producto',
        child: const Icon(Icons.add_rounded),
      ),
      body: inventoryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error al cargar el inventario:\n$e',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (items) => lotsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error al cargar los lotes:\n$e',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (lots) => _buildContent(items, lots),
        ),
      ),
    );
  }

  Widget _buildContent(List<InventoryItem> items, List<ProductLot> lots) {
    // Agrupa los lotes por producto para derivar stock y vencimiento.
    final grouped = <String, List<ProductLot>>{};
    for (final lot in lots) {
      grouped.putIfAbsent(lot.idProducto, () => []).add(lot);
    }

    final filtered = items.where((item) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return item.displayName.toLowerCase().contains(q) ||
          item.sku.toLowerCase().contains(q) ||
          (item.categoria?.toLowerCase().contains(q) ?? false);
    }).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(inventoryProvider.notifier).refresh();
        await ref.read(lotsProvider.notifier).refresh();
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre, SKU o categoría…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Sin productos registrados.'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final lotsOf = grouped[item.id] ?? const [];
                      final dates = lotsOf
                          .map((l) => l.fechaVencimiento)
                          .whereType<DateTime>()
                          .toList();
                      final nearest = dates.isEmpty
                          ? null
                          : dates.reduce(
                              (a, b) => a.isBefore(b) ? a : b,
                            );
                      return InventoryCard(
                        item: item,
                        lotCount: lotsOf.length,
                        nearestExpiry: nearest,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
