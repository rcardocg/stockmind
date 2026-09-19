/// ═════════════════════════════════════════════
/// FILE: lots_screen.dart
/// PURPOSE: Pantalla de gestión de lotes de inventario (equivalente a movimientos de stock)
/// STATUS: READY
/// NEXT PHASE: Filtros por vencimiento y estantería, masivo por producto en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/inventory_item_model.dart';
import '../../models/product_lot_model.dart';
import '../../models/shelf_model.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

/// Umbral de días para considerar un lote próximo a vencer.
const int _expiryWarningDays = 30;

class LotsScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: LotsScreen
  /// PURPOSE: Registro y seguimiento de lotes (entradas de stock por producto)
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const LotsScreen({super.key});

  @override
  ConsumerState<LotsScreen> createState() => _LotsScreenState();
}

class _LotsScreenState extends ConsumerState<LotsScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  Future<void> _openForm({
    List<InventoryItem> inventory = const [],
    List<Shelf> shelves = const [],
    ProductLot? existing,
  }) async {
    if (existing == null && inventory.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Primero debes registrar un producto en el catálogo de inventario',
          ),
        ),
      );
      return;
    }

    final result = await showDialog<ProductLot>(
      context: context,
      builder: (_) => _LotFormDialog(
        inventory: inventory,
        shelves: shelves,
        existing: existing,
      ),
    );
    if (result == null) return;

    try {
      if (existing == null) {
        await ref.read(lotsProvider.notifier).addLot(result);
      } else {
        await ref.read(lotsProvider.notifier).updateLot(result);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null ? 'Lote registrado' : 'Lote actualizado',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar: $e')),
        );
      }
      AppLogger.error('ERROR_LOT_FORM', e);
    }
  }

  Future<void> _confirmDelete(ProductLot lot) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar lote'),
        content: Text(
          '¿Seguro que deseas eliminar el lote ${lot.numeroLote}? Esta acción no se puede deshacer.',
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
      await ref.read(lotsProvider.notifier).deleteLot(lot.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lote eliminado')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar: $e')),
        );
      }
      AppLogger.error('ERROR_DELETE_LOT', e);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final lotsAsync = ref.watch(lotsProvider);
    final inventory = ref.watch(inventoryProvider).valueOrNull ??
        const <InventoryItem>[];
    final shelves =
        ref.watch(shelvesProvider).valueOrNull ?? const <Shelf>[];

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Lotes y Entradas',
        role: UserRole.WAREHOUSE,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(inventory: inventory, shelves: shelves),
        tooltip: 'Registrar lote',
        child: const Icon(Icons.add_rounded),
      ),
      body: lotsAsync.when(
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
        data: (lots) {
          final productName =
              <String, String>{for (final i in inventory) i.id: i.displayName};
          final shelfCode =
              <String, String>{for (final s in shelves) s.id: s.codigo};

          return RefreshIndicator(
            onRefresh: () => ref.read(lotsProvider.notifier).refresh(),
            child: lots.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 200),
                      Center(
                        child: Text('Sin lotes registrados.'),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 88),
                    itemCount: lots.length,
                    itemBuilder: (context, index) {
                      final lot = lots[index];
                      return _LotCard(
                        lot: lot,
                        productName: productName[lot.idProducto],
                        shelfCode:
                            lot.idEstanteria == null ? null : shelfCode[lot.idEstanteria],
                        onEdit: () => _openForm(
                          inventory: inventory,
                          shelves: shelves,
                          existing: lot,
                        ),
                        onDelete: () => _confirmDelete(lot),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

/// Tarjeta visual de un lote de inventario.
class _LotCard extends StatelessWidget {
  final ProductLot lot;
  final String? productName;
  final String? shelfCode;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _LotCard({
    required this.lot,
    this.productName,
    this.shelfCode,
    this.onEdit,
    this.onDelete,
  });

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  ({Color background, Color foreground, String label}) _expiryInfo() {
    final exp = lot.fechaVencimiento;
    if (exp == null) {
      return (
        background: AppTheme.surfaceSecondary,
        foreground: AppTheme.textSecondary,
        label: 'Sin vencimiento',
      );
    }
    final days = exp.difference(DateTime.now()).inDays;
    if (days < 0) {
      return (
        background: AppTheme.errorSoft,
        foreground: AppTheme.error,
        label: 'VENCIDO ${_fmtDate(exp)}',
      );
    }
    if (days <= _expiryWarningDays) {
      return (
        background: AppTheme.warningSoft,
        foreground: AppTheme.warning,
        label: 'VENCE EN $days DÍAS',
      );
    }
    return (
      background: AppTheme.successSoft,
      foreground: AppTheme.success,
      label: 'VENCE ${_fmtDate(exp)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final expiry = _expiryInfo();
    final estanteria = (shelfCode == null || shelfCode!.isEmpty)
        ? 'Sin estantería'
        : shelfCode;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.primarySoft,
              foregroundColor: AppTheme.primary,
              child: const Icon(Icons.local_shipping_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          productName ?? 'Producto no disponible',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: expiry.background,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          expiry.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: expiry.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lote ${lot.numeroLote} • $estanteria',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ingreso: ${_fmtDate(lot.fechaIngreso)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  if (lot.condicionesAlmacenamiento != null &&
                      lot.condicionesAlmacenamiento!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Condiciones: ${lot.condicionesAlmacenamiento}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            Column(
              children: [
                if (onEdit != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    color: AppTheme.primary,
                    tooltip: 'Editar lote',
                    onPressed: onEdit,
                  ),
                if (onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    color: AppTheme.error,
                    tooltip: 'Eliminar lote',
                    onPressed: onDelete,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Diálogo de creación / edición de un lote.
class _LotFormDialog extends StatefulWidget {
  final List<InventoryItem> inventory;
  final List<Shelf> shelves;
  final ProductLot? existing;

  const _LotFormDialog({
    required this.inventory,
    required this.shelves,
    this.existing,
  });

  @override
  State<_LotFormDialog> createState() => _LotFormDialogState();
}

class _LotFormDialogState extends State<_LotFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numeroLoteCtrl = TextEditingController(
    text: widget.existing?.numeroLote ?? '',
  );
  late final TextEditingController _condicionesCtrl = TextEditingController(
    text: widget.existing?.condicionesAlmacenamiento ?? '',
  );
  late DateTime _fechaIngreso = widget.existing?.fechaIngreso ?? DateTime.now();
  late DateTime? _fechaVencimiento = widget.existing?.fechaVencimiento;
  late String _productoId = widget.existing?.idProducto ?? '';
  late String _estanteriaId = widget.existing?.idEstanteria ?? '';

  @override
  void dispose() {
    _numeroLoteCtrl.dispose();
    _condicionesCtrl.dispose();
    super.dispose();
  }

  List<DropdownMenuItem<String>> _productItems() {
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: '',
        child: Text('Selecciona un producto'),
      ),
      ...widget.inventory.map(
        (i) => DropdownMenuItem(
          value: i.id,
          child: Text(i.displayName, overflow: TextOverflow.ellipsis),
        ),
      ),
    ];
    final known = widget.inventory.any((i) => i.id == _productoId);
    if (_productoId.isNotEmpty && !known) {
      items.insert(
        1,
        DropdownMenuItem(
          value: _productoId,
          child: const Text('(Producto no disponible)'),
        ),
      );
    }
    return items;
  }

  Future<void> _pickFechaIngreso() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaIngreso,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Fecha de ingreso',
    );
    if (picked != null) setState(() => _fechaIngreso = picked);
  }

  Future<void> _pickFechaVencimiento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaVencimiento ?? _fechaIngreso,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 20)),
      helpText: 'Fecha de vencimiento',
    );
    if (picked != null) setState(() => _fechaVencimiento = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      ProductLot(
        // El id se ignora en el insert (lo genera Postgres); placeholder para el assert del modelo.
        id: widget.existing?.id ??
            'pending-${DateTime.now().microsecondsSinceEpoch}',
        idProducto: _productoId,
        idEstanteria: _estanteriaId.isEmpty ? null : _estanteriaId,
        numeroLote: _numeroLoteCtrl.text.trim(),
        fechaIngreso: _fechaIngreso,
        fechaVencimiento: _fechaVencimiento,
        condicionesAlmacenamiento: _condicionesCtrl.text.trim().isEmpty
            ? null
            : _condicionesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                isEditing ? 'Editar Lote' : 'Registrar Lote',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _productoId,
                        decoration: const InputDecoration(
                          labelText: 'Producto *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: _productItems(),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'Selecciona un producto'
                            : null,
                        onChanged: (v) =>
                            setState(() => _productoId = v ?? ''),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _numeroLoteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Número de lote *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _pickFechaIngreso,
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Fecha de ingreso',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                child: Text(
                                  '${_fechaIngreso.day}/${_fechaIngreso.month}/${_fechaIngreso.year}',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: _pickFechaVencimiento,
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Fecha de vencimiento',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                child: Text(
                                  _fechaVencimiento == null
                                      ? 'Opcional'
                                      : '${_fechaVencimiento!.day}/${_fechaVencimiento!.month}/${_fechaVencimiento!.year}',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _estanteriaId,
                        decoration: const InputDecoration(
                          labelText: 'Estantería',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Sin estantería'),
                          ),
                          ...widget.shelves.map(
                            (s) => DropdownMenuItem(
                              value: s.id,
                              child: Text(s.codigo),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _estanteriaId = v ?? ''),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _condicionesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Condiciones de almacenamiento',
                          border: OutlineInputBorder(),
                          isDense: true,
                          hintText: 'Ej. Frío 2–8 °C',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      child: const Text('Guardar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
