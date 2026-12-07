/// ═════════════════════════════════════════════
/// FILE: lote_salida_screen.dart
/// PURPOSE: Wizard guiado de 3 pasos para registrar la salida de un lote del almacén.
/// STATUS: READY
/// ═════════════════════════════════════════════
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/theme.dart';
import '../../models/inventory_item_model.dart';
import '../../models/inventory_qr.dart';
import '../../models/shelf_model.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../repositories/inventory_flow_repository.dart';
import '../../repositories/simple_warehouse_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/inventory_qr_reader.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class LoteSalidaScreen extends ConsumerStatefulWidget {
  const LoteSalidaScreen({super.key});

  @override
  ConsumerState<LoteSalidaScreen> createState() => _LoteSalidaScreenState();
}

class _LoteSalidaScreenState extends ConsumerState<LoteSalidaScreen> {
  int _step = 0;
  bool _busy = false;
  String? _error;
  String? _qrError;

  // Paso 1
  String? _productId;
  String _search = '';

  // Paso 2
  String _tipo = 'consumo';
  String? _shelfId;
  String? _existenceId;
  String? _lotId; // para backend simple (warehouse_simple)
  final _cantidadCtrl = TextEditingController();
  final _motivoCtrl = TextEditingController();
  final _excepcionCtrl = TextEditingController();

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _cantidadCtrl.addListener(_rebuild);
    _motivoCtrl.addListener(_rebuild);
  }

  @override
  void dispose() {
    _cantidadCtrl.removeListener(_rebuild);
    _motivoCtrl.removeListener(_rebuild);
    _cantidadCtrl.dispose();
    _motivoCtrl.dispose();
    _excepcionCtrl.dispose();
    super.dispose();
  }

  InventoryItem? _product(List<InventoryItem> products) {
    for (final p in products) {
      if (p.id == _productId) return p;
    }
    return null;
  }

  Shelf? _shelf(List<Shelf> shelves) {
    for (final s in shelves) {
      if (s.id == _shelfId) return s;
    }
    return null;
  }

  Future<void> _scanQr() async {
    try {
      setState(() => _qrError = null);
      final selection = await readInventoryQr(context, ref);
      if (selection == null || !mounted) return;
      final record = Map<String, dynamic>.from(selection.data['registro']);
      if (selection.qr.type == InventoryQrType.lote &&
          (record['revision_pendiente'] == true || record['bloqueado'] == true))
        throw const FormatException('El lote requiere revisión o está bloqueado.');
      final seed = inventoryQrFields(selection.qr, record);
      setState(() {
        if (seed['producto_id'] != null) _productId = seed['producto_id'];
        if (seed['ubicacion_id'] != null) _shelfId = seed['ubicacion_id'];
        if (selection.qr.type == InventoryQrType.lote) _lotId = selection.qr.id;
        _existenceId = null;
        _qrError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _qrError = '$e');
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final isSimple = ref.read(inventoryConsultationOnlyProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (isSimple) {
        final simpleRepo = ref.read(simpleWarehouseRepositoryProvider);
        final cantidad = num.tryParse(_cantidadCtrl.text);
        await simpleRepo.call(
          'salida',
          data: {
            'lote_id': _lotId,
            'cantidad': cantidad,
            'fecha': DateTime.now().toUtc().toIso8601String(),
            'motivo': _motivoCtrl.text.trim(),
            if (_excepcionCtrl.text.trim().isNotEmpty)
              'especificaciones': _excepcionCtrl.text.trim(),
          },
          id: InventoryFlowRepository.operationId(),
        );
        ref.invalidate(simpleWarehouseProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Salida registrada. Revisa el historial para confirmar.'),
          ));
          Navigator.pop(context);
        }
        return;
      }
      final repository = ref.read(inventoryFlowRepositoryProvider);
      final cantidad = num.tryParse(_cantidadCtrl.text);
      final data = {
        if (_existenceId != null) 'existencia_id': _existenceId,
        if (_existenceId == null) 'producto_id': _productId,
        if (_existenceId == null) 'ubicacion_id': _shelfId,
        'cantidad': cantidad,
        'tipo': _tipo,
        'motivo': _motivoCtrl.text.trim(),
        if (_excepcionCtrl.text.trim().isNotEmpty)
          'excepcion': _excepcionCtrl.text.trim(),
      };
      await repository.execute(
        InventoryFlowRepository.operationId(),
        'salida',
        data,
      );
      ref.invalidate(inventoryFlowRowsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Salida registrada. Revisa el historial para confirmar.'),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Error al registrar salida: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _canAdvance(InventoryItem? product, List<Map<String, dynamic>> stock) {
    final isSimple = ref.read(inventoryConsultationOnlyProvider);
    switch (_step) {
      case 0:
        return _productId != null;
      case 1:
        final qty = num.tryParse(_cantidadCtrl.text);
        final baseCheck = qty != null && qty > 0 && _motivoCtrl.text.trim().isNotEmpty;
        if (isSimple) return baseCheck && _lotId != null;
        return baseCheck;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSimple = ref.watch(inventoryConsultationOnlyProvider);
    final products = ref.watch(inventoryProvider).valueOrNull ?? <InventoryItem>[];
    final shelves = ref.watch(shelvesProvider).valueOrNull ?? <Shelf>[];
    final qrTypes = ref.watch(inventoryQrTypesProvider).valueOrNull ?? <InventoryQrType>{};
    final stockAsync = ref.watch(inventoryFlowRowsProvider('stock_inventario'));
    final stock = stockAsync.valueOrNull ?? <Map<String, dynamic>>[];

    final simpleSnapshot = isSimple ? ref.watch(simpleWarehouseProvider).valueOrNull : null;
    final allSimpleLots = simpleSnapshot != null
        ? List<Map<String, dynamic>>.from(simpleSnapshot['lotes'] as List)
        : <Map<String, dynamic>>[];
    final simpleLots = allSimpleLots
        .where((l) => l['id_producto'] == _productId && (l['cantidad'] as num? ?? 0) > 0)
        .toList();
    final activeLot = isSimple
        ? allSimpleLots.where((l) => l['id'] == _lotId).firstOrNull
        : null;

    final product = _product(products);
    final shelf = _shelf(shelves);

    // Existencias disponibles para el producto+estantería seleccionados (backend completo)
    final disponibles = stock.where((s) {
      if (s['producto_id'] != _productId) return false;
      if (_shelfId != null && s['ubicacion_id'] != _shelfId) return false;
      if (['baja', 'ajuste'].contains(_tipo))
        return (s['cantidad'] as num? ?? 0) > 0 && s['estado'] != 'transito';
      return (s['disponible'] as num? ?? 0) > 0;
    }).toList();

    final steps = [
      Step(
        title: const Text('Producto'),
        isActive: _step >= 0,
        state: _step > 0 && product != null ? StepState.complete : StepState.indexed,
        content: _StepContent(
          children: [
            if (qrTypes.isNotEmpty) ...[
              FilledButton.icon(
                onPressed: _scanQr,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR de producto, lote o estantería'),
              ),
              const SizedBox(height: 12),
            ],
            if (_qrError != null && _step == 0) ...[
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
              const SizedBox(height: 8),
            ],
            TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre o SKU',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('prod-$_productId'),
              initialValue: _productId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Producto *'),
              items: [
                for (final p in products.where((p) =>
                    p.isActive &&
                    p.tipo != 'pendiente_revision' &&
                    (_search.isEmpty ||
                        p.displayName.toLowerCase().contains(_search.toLowerCase()) ||
                        p.sku.toLowerCase().contains(_search.toLowerCase()))))
                  DropdownMenuItem(
                    value: p.id,
                    child: Text('${p.displayName} · ${p.unidadBase}'),
                  ),
              ],
              onChanged: (v) => setState(() {
                _productId = v;
                _shelfId = null;
                _existenceId = null;
                _lotId = null;
                _qrError = null;
              }),
            ),
            if (product != null) ...[
              const SizedBox(height: 8),
              Text(
                'Tipo: ${product.tipo} · Unidad: ${product.unidadBase}',
                style: AppTheme.styles(context).supportingText,
              ),
            ],
          ],
        ),
      ),
      Step(
        title: const Text('Detalles de la salida'),
        isActive: _step >= 1,
        state: _step > 1 ? StepState.complete : StepState.indexed,
        content: _StepContent(
          children: isSimple ? [
            if (simpleLots.isEmpty)
              const Text('No hay lotes con existencias para este producto.')
            else
              DropdownButtonFormField<String>(
                key: ValueKey('lot-$_lotId-$_productId'),
                initialValue: _lotId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Lote *'),
                items: [
                  for (final lot in simpleLots)
                    DropdownMenuItem(
                      value: lot['id'] as String?,
                      child: Text(
                        '${lot['numero_lote'] ?? 'Sin referencia'} · ${lot['cantidad']} unid',
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _lotId = v),
              ),
            if (qrTypes.contains(InventoryQrType.lote)) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _scanQr,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR de lote'),
              ),
            ],
            if (_qrError != null && _step == 1) ...[
              const SizedBox(height: 8),
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _cantidadCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Cantidad *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _motivoCtrl,
              decoration: const InputDecoration(labelText: 'Motivo *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _excepcionCtrl,
              decoration: const InputDecoration(
                labelText: 'Observaciones (opcional)',
              ),
            ),
          ] : [
            DropdownButtonFormField<String>(
              key: ValueKey('tipo-$_tipo'),
              initialValue: _tipo,
              decoration: const InputDecoration(labelText: 'Tipo de salida *'),
              items: const [
                DropdownMenuItem(value: 'consumo', child: Text('Consumo')),
                DropdownMenuItem(value: 'venta', child: Text('Venta')),
                DropdownMenuItem(value: 'baja', child: Text('Baja')),
                DropdownMenuItem(value: 'ajuste', child: Text('Ajuste')),
              ],
              onChanged: (v) => setState(() {
                _tipo = v!;
                _existenceId = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('shelf-$_shelfId-$_productId'),
              initialValue: _shelfId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Estantería de origen'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Cualquier estantería (FEFO/FIFO)'),
                ),
                for (final s in shelves.where((s) =>
                    s.isActive &&
                    stock.any((st) =>
                        st['producto_id'] == _productId &&
                        st['ubicacion_id'] == s.id &&
                        (st['disponible'] as num? ?? 0) > 0)))
                  DropdownMenuItem(value: s.id, child: Text(s.codigo)),
              ],
              onChanged: (v) => setState(() {
                _shelfId = v;
                _existenceId = null;
                _qrError = null;
              }),
            ),
            if (qrTypes.contains(InventoryQrType.estanteria) ||
                qrTypes.contains(InventoryQrType.lote)) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _scanQr,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear lote u origen'),
              ),
            ],
            if (_qrError != null && _step == 1) ...[
              const SizedBox(height: 8),
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: ValueKey('ex-$_existenceId-$_productId-$_shelfId-$_tipo'),
              initialValue: _existenceId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Existencia específica (opcional)',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Automático FEFO / FIFO'),
                ),
                for (final s in disponibles)
                  DropdownMenuItem(
                    value: s['id'] as String?,
                    child: Text(
                      '${s['identificador'] ?? s['numero_lote'] ?? s['fecha_recepcion']} · disponible: ${s['disponible']}',
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _existenceId = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cantidadCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Cantidad *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _motivoCtrl,
              decoration: const InputDecoration(labelText: 'Motivo *'),
            ),
            if (_existenceId != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _excepcionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Motivo de excepción FEFO/FIFO (si aplica)',
                ),
              ),
            ],
          ],
        ),
      ),
      Step(
        title: const Text('Confirmar'),
        isActive: _step >= 2,
        state: StepState.indexed,
        content: _StepContent(
          children: [
            if (_error != null) ...[
              Text(_error!, style: AppTheme.styles(context).qrErrorText),
              const SizedBox(height: 12),
            ],
            _SummaryCard(
              rows: isSimple ? [
                ('Producto', product?.displayName ?? '—'),
                ('Lote', activeLot?['numero_lote']?.toString() ?? '—'),
                ('Cantidad', '${_cantidadCtrl.text} ${product?.unidadBase ?? ''}'),
                ('Motivo', _motivoCtrl.text),
              ] : [
                ('Producto', product?.displayName ?? '—'),
                ('Tipo', _tipo),
                ('Estantería', shelf?.codigo ?? 'Automático FEFO/FIFO'),
                if (_existenceId != null) ('Existencia', _existenceId!.substring(0, 8)),
                ('Cantidad', '${_cantidadCtrl.text} ${product?.unidadBase ?? ''}'),
                ('Motivo', _motivoCtrl.text),
              ],
            ),
            const SizedBox(height: 20),
            if (_busy)
              const Center(child: CircularProgressIndicator())
            else
              FilledButton(
                onPressed: _submit,
                child: const Text('Registrar salida'),
              ),
          ],
        ),
      ),
    ];

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: AppBar(title: const Text('Registrar salida')),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) {
          if (i < _step) setState(() => _step = i);
        },
        onStepContinue: _step < 2 && _canAdvance(product, stock)
            ? () => setState(() => _step++)
            : null,
        onStepCancel:
            _step > 0 ? () => setState(() => _step--) : null,
        controlsBuilder: (context, details) {
          if (_step == 2) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                FilledButton(
                  onPressed: _canAdvance(product, stock)
                      ? details.onStepContinue
                      : null,
                  child: const Text('Continuar'),
                ),
                if (_step > 0) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Atrás'),
                  ),
                ],
              ],
            ),
          );
        },
        steps: steps,
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────

class _StepContent extends StatelessWidget {
  final List<Widget> children;
  const _StepContent({required this.children});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  final List<(String, String)> rows;
  const _SummaryCard({required this.rows});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text(
                          row.$1,
                          style: AppTheme.styles(context).supportingText,
                        ),
                      ),
                      Expanded(child: Text(row.$2)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}
