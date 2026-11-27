/// ═════════════════════════════════════════════
/// FILE: inventory_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda del catálogo de inventario del almacén
/// STATUS: READY
/// NEXT PHASE: Filtros por categoría y acciones editar/despachar en Fase 2
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';

import '../../widgets/clinical_layout.dart';

import '../../models/inventory_qr.dart';
import 'inventory_qr_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/inventory_item_model.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../repositories/simple_warehouse_repository.dart';
import 'register_product_screen.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/inventory_card.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

String _two(int v) => v.toString().padLeft(2, '0');
String _fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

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
    final consultationOnly = ref.watch(inventoryConsultationOnlyProvider);
    final lotsAsync = consultationOnly
        ? const AsyncData<List<Map<String, dynamic>>>([])
        : ref.watch(inventoryFlowRowsProvider('stock_inventario'));

    return ApplicationScaffold(
      module: AppModule.warehouse,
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
      body: ClinicalContent(
        child: inventoryAsync.when(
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
      ),
    );
  }

  void _showProductLots(
    BuildContext context,
    WidgetRef ref,
    InventoryItem item,
    List<Map<String, dynamic>> fullBackendLots,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProductLotSheet(
        item: item,
        fullBackendLots: fullBackendLots,
        onEdit: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RegisterProductScreen(item: item),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    List<InventoryItem> items,
    List<Map<String, dynamic>> lots,
  ) {
    // Agrupa los lotes por producto para derivar stock y vencimiento.
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final lot in lots) {
      grouped.putIfAbsent(lot['producto_id'] as String, () => []).add(lot);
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
        if (ref.read(inventoryConsultationOnlyProvider)) return;
        ref.invalidate(inventoryFlowRowsProvider('stock_inventario'));
        await ref.read(inventoryFlowRowsProvider('stock_inventario').future);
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
                          .where((l) => (l['disponible'] as num) > 0)
                          .map(
                            (l) => DateTime.tryParse(
                              l['vencimiento'] as String? ?? '',
                            ),
                          )
                          .whereType<DateTime>()
                          .toList();
                      final nearest = dates.isEmpty
                          ? null
                          : dates.reduce((a, b) => a.isBefore(b) ? a : b);
                      return InkWell(
                        onTap: () => _showProductLots(
                          context,
                          ref,
                          item,
                          lotsOf,
                        ),
                        child: InventoryCard(
                          consultationOnly: ref.watch(
                            inventoryConsultationOnlyProvider,
                          ),
                          item: item,
                          onQr:
                              item.isActive &&
                                  (ref
                                              .watch(inventoryQrTypesProvider)
                                              .valueOrNull ??
                                          {})
                                      .contains(InventoryQrType.producto)
                              ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => InventoryQrScreen(
                                      initialQr: InventoryQr(
                                        type: InventoryQrType.producto,
                                        id: item.id,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                          lotCount: lotsOf
                              .map((l) => l['lote_id'])
                              .whereType<String>()
                              .toSet()
                              .length,
                          available: lotsOf.fold<num>(
                            0,
                            (sum, l) => sum + (l['disponible'] as num),
                          ),
                          nearestExpiry: nearest,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────
// Bottom sheet: lotes de un producto
// ───────────────────────────────────────────

class _ProductLotSheet extends ConsumerWidget {
  const _ProductLotSheet({
    required this.item,
    required this.fullBackendLots,
    required this.onEdit,
  });

  final InventoryItem item;
  final List<Map<String, dynamic>> fullBackendLots;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSimple = ref.watch(inventoryConsultationOnlyProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    List<Map<String, dynamic>> lots;
    if (isSimple) {
      final snapshot = ref.watch(simpleWarehouseProvider).valueOrNull;
      final all = snapshot != null
          ? List<Map<String, dynamic>>.from(snapshot['lotes'] as List)
          : <Map<String, dynamic>>[];
      lots = all.where((l) => l['id_producto'] == item.id).toList();
    } else {
      lots = fullBackendLots;
    }

    lots = [...lots]..sort((a, b) {
        final da = DateTime.tryParse('${a['fecha_vencimiento'] ?? a['fecha_ingreso'] ?? ''}');
        final db = DateTime.tryParse('${b['fecha_vencimiento'] ?? b['fecha_ingreso'] ?? ''}');
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });

    final totalDisponible = lots.fold<num>(
      0,
      (s, l) => s + ((l['disponible'] ?? l['cantidad'] ?? 0) as num),
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, controller) => Column(
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${item.sku} · ${item.unidadBase}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Editar'),
                ),
              ],
            ),
          ),
          // Totales chip
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                _Chip(
                  icon: Icons.layers_outlined,
                  label: '${lots.length} lote${lots.length == 1 ? '' : 's'}',
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                _Chip(
                  icon: Icons.inventory_2_outlined,
                  label: '$totalDisponible ${item.unidadBase} disponibles',
                  color: scheme.secondary,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Lista de lotes
          Expanded(
            child: lots.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.layers_clear_outlined,
                            size: 40,
                            color: scheme.outlineVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Sin lotes registrados para este producto.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: controller,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: lots.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (_, i) => _LotTile(
                      lot: lots[i],
                      unidad: item.unidadBase,
                      isSimple: isSimple,
                    ),
                  ),
          ),
          // Acciones
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, RouteNames.LOTE_ENTRADA);
                      },
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Registrar lote'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, RouteNames.LOTE_SALIDA);
                      },
                      icon: const Icon(Icons.upload_outlined),
                      label: const Text('Registrar salida'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _LotTile extends StatelessWidget {
  const _LotTile({
    required this.lot,
    required this.unidad,
    required this.isSimple,
  });
  final Map<String, dynamic> lot;
  final String unidad;
  final bool isSimple;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cantidad = (lot['disponible'] ?? lot['cantidad'] ?? 0) as num;
    final numero = lot['numero_lote']?.toString() ?? '—';
    final proveedor = lot['proveedor']?.toString();
    final estanteria = lot['estanteria']?.toString() ?? lot['id_estanteria']?.toString();
    final rawExpiry = lot['fecha_vencimiento']?.toString() ??
        lot['vencimiento']?.toString() ?? '';
    final expiry = rawExpiry.length >= 10
        ? DateTime.tryParse(rawExpiry)
        : null;
    final rawIngreso = lot['fecha_ingreso']?.toString() ??
        lot['creado_en']?.toString() ?? '';
    final ingreso = rawIngreso.isNotEmpty ? DateTime.tryParse(rawIngreso) : null;
    final agotado = cantidad <= 0;
    final proxVencer = expiry != null &&
        expiry.isAfter(DateTime.now()) &&
        expiry.isBefore(DateTime.now().add(const Duration(days: 30)));

    Color statusColor = agotado
        ? scheme.error
        : proxVencer
            ? scheme.tertiary
            : scheme.primary;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          agotado
              ? Icons.layers_clear_outlined
              : proxVencer
                  ? Icons.event_busy_outlined
                  : Icons.layers_outlined,
          size: 20,
          color: statusColor,
        ),
      ),
      title: Text(
        'Lote $numero',
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        [
          '$cantidad $unidad',
          if (proveedor case final p?) p,
          if (estanteria case final e?) 'Ubic: $e',
          if (ingreso != null) 'Ingreso: ${_fmtDate(ingreso.toLocal())}',
          if (expiry != null) 'Vence: ${_fmtDate(expiry.toLocal())}',
        ].join(' · '),
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
