/// ═════════════════════════════════════════════
/// FILE: shelves_screen.dart
/// PURPOSE: Pantalla de gestión de estanterías físicas del almacén
/// STATUS: READY
/// NEXT PHASE: Capacidad y asignación de ubicaciones por estantería en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/shelf_model.dart';
import '../../providers/shelf_provider.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class ShelvesScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: ShelvesScreen
  /// PURPOSE: Alta y administración de estanterías del almacén
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const ShelvesScreen({super.key});

  @override
  ConsumerState<ShelvesScreen> createState() => _ShelvesScreenState();
}

class _ShelvesScreenState extends ConsumerState<ShelvesScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  Future<void> _openAddDialog() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva Estantería'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Código',
            hintText: 'Ej. EST-A-01',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(ctx, controller.text.trim());
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || code.isEmpty) return;

    try {
      await ref.read(shelvesProvider.notifier).addShelf(
            Shelf(
              // El id se ignora en el insert (lo genera Postgres); placeholder para el assert del modelo.
              id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
              codigo: code,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Estantería registrada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo registrar: $e')),
        );
      }
    }
  }

  Future<void> _confirmDelete(Shelf shelf) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar estantería'),
        content: Text(
          '¿Seguro que deseas eliminar la estantería ${shelf.codigo}?\n\n'
          'Atención: no se podrá eliminar si tiene lotes asignados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(shelvesProvider.notifier).deleteShelf(shelf.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Estantería eliminada')),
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

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final shelvesAsync = ref.watch(shelvesProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Estanterías',
        role: UserRole.WAREHOUSE,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddDialog,
        tooltip: 'Nueva estantería',
        child: const Icon(Icons.add_rounded),
      ),
      body: shelvesAsync.when(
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
                    onDelete: () => _confirmDelete(shelves[index]),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Tarjeta visual de una estantería del almacén.
class _ShelfCard extends StatelessWidget {
  final Shelf shelf;
  final VoidCallback onDelete;

  const _ShelfCard({
    required this.shelf,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: AppTheme.primarySoft,
            foregroundColor: AppTheme.primary,
            child: const Icon(Icons.warehouse_rounded),
          ),
          title: Text(
            shelf.codigo,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: AppTheme.textPrimary,
            ),
          ),
          subtitle: Text(
            shelf.isActive ? 'Activa' : 'Inactiva',
            style: TextStyle(
              fontSize: 12,
              color: shelf.isActive ? AppTheme.success : AppTheme.textMuted,
            ),
          ),
          trailing: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppTheme.error,
            tooltip: 'Eliminar estantería',
            onPressed: onDelete,
          ),
        ),
      ),
    );
  }
}
