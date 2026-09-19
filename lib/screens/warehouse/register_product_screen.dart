/// ═════════════════════════════════════════════
/// FILE: register_product_screen.dart
/// PURPOSE: Pantalla para el registro de nuevos productos de inventario (con lote inicial opcional)
/// STATUS: READY
/// NEXT PHASE: Validación de duplicados de SKU contra el catálogo en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/inventory_item_model.dart';
import '../../models/product_lot_model.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../utils/app_logger.dart';
import '../../utils/validators.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class RegisterProductScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: RegisterProductScreen
  /// PURPOSE: Registrar un producto nuevo en el catálogo de inventario
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const RegisterProductScreen({super.key});

  @override
  ConsumerState<RegisterProductScreen> createState() =>
      _RegisterProductScreenState();
}

class _RegisterProductScreenState extends ConsumerState<RegisterProductScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  String _errorMessage = '';

  final _skuCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _categoriaCtrl = TextEditingController();
  final _loteCtrl = TextEditingController();
  final _condicionesCtrl = TextEditingController();

  bool _registrarLote = false;
  DateTime _fechaIngreso = DateTime.now();
  DateTime? _fechaVencimiento;
  String _estanteriaId = '';

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void dispose() {
    _skuCtrl.dispose();
    _nombreCtrl.dispose();
    _categoriaCtrl.dispose();
    _loteCtrl.dispose();
    _condicionesCtrl.dispose();
    super.dispose();
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });

    try {
      final item = InventoryItem(
        // El id se ignora en el insert (lo genera Postgres); placeholder para el assert del modelo.
        id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
        sku: _skuCtrl.text.trim(),
        nombre: _nombreCtrl.text.trim().isEmpty
            ? null
            : _nombreCtrl.text.trim(),
        categoria: _categoriaCtrl.text.trim().isEmpty
            ? null
            : _categoriaCtrl.text.trim(),
      );

      final created = await ref.read(inventoryProvider.notifier).addItem(item);

      if (_registrarLote) {
        final lote = ProductLot(
          // El id se ignora en el insert (lo genera Postgres); placeholder para el assert del modelo.
          id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
          idProducto: created.id,
          idEstanteria: _estanteriaId.isEmpty ? null : _estanteriaId,
          numeroLote: _loteCtrl.text.trim(),
          fechaIngreso: _fechaIngreso,
          fechaVencimiento: _fechaVencimiento,
          condicionesAlmacenamiento: _condicionesCtrl.text.trim().isEmpty
              ? null
              : _condicionesCtrl.text.trim(),
        );
        await ref.read(lotsProvider.notifier).addLot(lote);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Producto registrado correctamente')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo registrar: $e');
      AppLogger.error('ERROR_REGISTER_PRODUCT', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final shelvesAsync = ref.watch(shelvesProvider);
    final shelves = shelvesAsync.value ?? [];

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Registrar Producto',
        role: UserRole.WAREHOUSE,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'DATOS DEL PRODUCTO',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _skuCtrl,
              decoration: const InputDecoration(
                labelText: 'SKU *',
                border: OutlineInputBorder(),
                isDense: true,
                hintText: 'Ej. MED-001',
              ),
              textCapitalization: TextCapitalization.characters,
              validator: Validators.validateSku,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre del producto',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _categoriaCtrl,
              decoration: const InputDecoration(
                labelText: 'Categoría',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              value: _registrarLote,
              onChanged: (v) => setState(() => _registrarLote = v ?? false),
              title: const Text(
                'Registrar lote inicial',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Opcional: puedes agregar lotes más adelante',
                style: TextStyle(fontSize: 12),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            if (_registrarLote) ...[
              const SizedBox(height: 8),
              const Text(
                'DATOS DEL LOTE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _loteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Número de lote *',
                  border: OutlineInputBorder(),
                  isDense: true,
                  hintText: 'Ej. L-2025-001',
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
                  ...shelves.map(
                    (s) => DropdownMenuItem(
                      value: s.id,
                      child: Text(s.codigo),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _estanteriaId = v ?? ''),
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
            if (_errorMessage.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage,
                style: const TextStyle(color: AppTheme.error, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Guardando…' : 'Guardar Producto'),
            ),
          ],
        ),
      ),
    );
  }
}
