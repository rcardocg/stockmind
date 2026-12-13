/// ═════════════════════════════════════════════
/// FILE: shelves_screen.dart
/// PURPOSE: Pantalla de listado de estanterías del almacén
/// STATUS: READY
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../navigation/route_names.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/enums.dart';
import '../../models/shelf_model.dart';
import '../../models/inventory_qr.dart';
import '../../providers/shelf_provider.dart';
import '../../widgets/custom_app_bar.dart';
import 'inventory_qr_screen.dart';
import '../../providers/inventory_flow_provider.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class ShelvesScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: ShelvesScreen
  /// PURPOSE: Listado y administración de estanterías del almacén
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const ShelvesScreen({super.key});

  @override
  ConsumerState<ShelvesScreen> createState() => _ShelvesScreenState();
}

class _ShelvesScreenState extends ConsumerState<ShelvesScreen> {
  Future<void> _confirmDelete(Shelf shelf) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desactivar ubicación'),
        content: Text(
          '¿Seguro que deseas desactivar la ubicación ${shelf.codigo}?\n\n'
          'Primero traslade todas sus existencias.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
            ),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(shelvesProvider.notifier).deleteShelf(shelf.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ubicación desactivada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar: $e')),
        );
      }
    }
  }

  void _openDetail({Shelf? shelf}) {
    Navigator.pushNamed(
      context,
      RouteNames.SHELF_DETAIL,
      arguments: shelf,
    ).then((_) {
      // Refrescar la lista al volver por si se guardó algo
      ref.read(shelvesProvider.notifier).refresh();
    });
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final shelvesAsync = ref.watch(shelvesProvider);
    final consultaOnly = ref.watch(inventoryConsultationOnlyProvider);

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: const CustomAppBar(
        title: 'Estanterías',
        role: UserRole.WAREHOUSE,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: consultaOnly ? null : () => _openDetail(),
        tooltip: 'Nueva estantería',
        child: const Icon(Icons.add_rounded),
      ),
      body: ClinicalContent(
        child: shelvesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error al cargar las estanterías:\n$e',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (shelves) => RefreshIndicator(
            onRefresh: () => ref.read(shelvesProvider.notifier).refresh(),
            child: shelves.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 200),
                      Center(child: Text('Sin estanterías registradas.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 88),
                    itemCount: shelves.length,
                    itemBuilder: (context, index) => _ShelfCard(
                      shelf: shelves[index],
                      onDelete: consultaOnly
                          ? null
                          : () => _confirmDelete(shelves[index]),
                      onEdit: consultaOnly
                          ? null
                          : () => _openDetail(shelf: shelves[index]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta visual de una estantería del almacén.
class _ShelfCard extends ConsumerWidget {
  final Shelf shelf;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;

  const _ShelfCard({
    required this.shelf,
    required this.onDelete,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.colors(context).borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: AppTheme.colors(context).primarySoft,
            foregroundColor: AppTheme.colors(context).primary,
            child: const Icon(Icons.warehouse_rounded),
          ),
          title: Text(
            shelf.codigo,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: AppTheme.colors(context).textPrimary,
            ),
          ),
          subtitle: Text(
            '${shelf.isActive ? 'Activa' : 'Inactiva'} · Capacidad: ${shelf.capacidad ?? 'Sin medir'}\n${shelf.condiciones.isEmpty ? 'Sin condiciones especiales' : shelf.condiciones.join(', ')}',
            style: TextStyle(
              fontSize: 12,
              color: shelf.isActive
                  ? AppTheme.colors(context).success
                  : AppTheme.colors(context).textMuted,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Configurar estantería',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Ver QR de la estantería',
                icon: const Icon(Icons.qr_code),
                onPressed:
                    !shelf.isActive ||
                        !(ref.watch(inventoryQrTypesProvider).valueOrNull ?? {})
                            .contains(InventoryQrType.estanteria)
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => InventoryQrScreen(
                            initialQr: InventoryQr(
                              type: InventoryQrType.estanteria,
                              id: shelf.id,
                            ),
                          ),
                        ),
                      ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppTheme.colors(context).error,
                tooltip: 'Desactivar ubicación',
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
