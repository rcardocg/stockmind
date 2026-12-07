/// ═════════════════════════════════════════════
/// FILE: lote_entrada_screen.dart
/// PURPOSE: Wizard guiado de 4 pasos para registrar la entrada de un lote al almacén.
/// STATUS: READY
/// ═════════════════════════════════════════════
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/inventory_item_model.dart';
import '../../models/inventory_qr.dart';
import '../../models/shelf_model.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../navigation/route_names.dart';
import '../../repositories/inventory_flow_repository.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/simple_warehouse_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/inventory_qr_reader.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class LoteEntradaScreen extends ConsumerStatefulWidget {
  const LoteEntradaScreen({super.key});

  @override
  ConsumerState<LoteEntradaScreen> createState() => _LoteEntradaScreenState();
}

class _LoteEntradaScreenState extends ConsumerState<LoteEntradaScreen> {
  int _step = 0;
  bool _busy = false;
  String? _error;
  String? _qrError;

  // Paso 1
  String? _productId;
  String _search = '';

  // Paso 2
  final _providerCtrl = TextEditingController();
  final _fechaCtrl = TextEditingController();
  final _loteCtrl = TextEditingController();
  final _cantidadCtrl = TextEditingController();
  final _unidadCtrl = TextEditingController();
  final _costoCtrl = TextEditingController(text: '0');
  final _vencimientoCtrl = TextEditingController();
  final _identificadorCtrl = TextEditingController();
  final _serieCtrl = TextEditingController();
  final _responsableCtrl = TextEditingController();
  final _condicionCtrl = TextEditingController();
  final _mantenimientoCtrl = TextEditingController();
  final _calibracionCtrl = TextEditingController();
  final _revisionCtrl = TextEditingController();

  // Paso 3
  String? _shelfId;

  // Paso 4: id recibción guardada (para validar si falla el segundo paso)
  String? _draftId;

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _fechaCtrl.text = DateTime.now().toUtc().toIso8601String();
    for (final c in [
      _providerCtrl, _cantidadCtrl, _costoCtrl, _unidadCtrl,
      _loteCtrl, _vencimientoCtrl, _identificadorCtrl,
      _responsableCtrl, _condicionCtrl,
    ]) {
      c.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _providerCtrl, _cantidadCtrl, _costoCtrl, _unidadCtrl,
      _loteCtrl, _vencimientoCtrl, _identificadorCtrl,
      _responsableCtrl, _condicionCtrl,
    ]) {
      c.removeListener(_rebuild);
    }
    for (final c in [
      _providerCtrl, _fechaCtrl, _loteCtrl, _cantidadCtrl, _unidadCtrl,
      _costoCtrl, _vencimientoCtrl, _identificadorCtrl, _serieCtrl,
      _responsableCtrl, _condicionCtrl, _mantenimientoCtrl,
      _calibracionCtrl, _revisionCtrl,
    ]) {
      c.dispose();
    }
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
      final seed = inventoryQrFields(selection.qr, record);
      setState(() {
        if (seed['producto_id'] != null) _productId = seed['producto_id'];
        if (seed['ubicacion_id'] != null) _shelfId = seed['ubicacion_id'];
        if (seed['numero_lote'] != null) _loteCtrl.text = '${seed['numero_lote']}';
        if (seed['vencimiento'] != null) _vencimientoCtrl.text = '${seed['vencimiento']}';
        // Auto-avance: saltar pasos ya cubiertos por el QR
        if (_productId != null && _shelfId != null && _step <= 2) {
          _step = 2; // producto + estantería listos → ir a Ubicación
        } else if (_productId != null && _step == 0) {
          _step = 1; // solo producto → ir a Detalles
        }
      });
    } catch (e) {
      if (mounted) setState(() => _qrError = '$e');
    }
  }

  Future<void> _goCreateProduct() async {
    await Navigator.pushNamed(context, RouteNames.REGISTER_PRODUCT);
    if (!mounted) return;
    ref.invalidate(inventoryProvider);
  }

  Future<void> _scanShelf() async {
    try {
      setState(() => _qrError = null);
      final selection = await readInventoryQr(
        context,
        ref,
        expectedType: InventoryQrType.estanteria,
      );
      if (selection == null || !mounted) return;
      setState(() => _shelfId = selection.qr.id);
    } catch (e) {
      if (mounted) setState(() => _qrError = '$e');
    }
  }

  Future<void> _submit(String mode) async {
    if (_busy) return;
    final isSimple = ref.read(inventoryConsultationOnlyProvider);
    final original = OrganizationRepository.current;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (isSimple) {
        final simpleRepo = ref.read(simpleWarehouseRepositoryProvider);
        final cantidad = num.tryParse(_cantidadCtrl.text);
        await simpleRepo.call(
          'ingreso',
          data: {
            'producto_id': _productId,
            'destino_id': _shelfId,
            'proveedor': _providerCtrl.text.trim(),
            if (_loteCtrl.text.trim().isNotEmpty) 'numero_lote': _loteCtrl.text.trim(),
            'cantidad': cantidad,
            'fecha': _fechaCtrl.text,
            'motivo': 'Entrada directa',
            if (_vencimientoCtrl.text.trim().isNotEmpty) 'vencimiento': _vencimientoCtrl.text.trim(),
            if (_identificadorCtrl.text.trim().isNotEmpty) 'especificaciones': _identificadorCtrl.text.trim(),
            if (_condicionCtrl.text.trim().isNotEmpty) 'condiciones_almacenamiento': _condicionCtrl.text.trim(),
          },
          id: InventoryFlowRepository.operationId(),
        );
        ref.invalidate(simpleWarehouseProvider);
        ref.invalidate(inventoryProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Lote registrado. Consulta las unidades en Lotes.'),
          ));
          Navigator.pop(context);
        }
        return;
      }
      final repository = ref.read(inventoryFlowRepositoryProvider);
      String? recepcionId = _draftId;
      if (recepcionId == null) {
        final cantidad = num.tryParse(_cantidadCtrl.text);
        final costo = num.tryParse(_costoCtrl.text);
        final data = {
          'proveedor': _providerCtrl.text.trim(),
          'fecha': _fechaCtrl.text,
          'motivo': 'Entrada directa',
          'lineas': [
            {
              'producto_id': _productId,
              'ubicacion_id': _shelfId,
              'cantidad': cantidad,
              'unidad': _unidadCtrl.text.trim(),
              'factor': 1,
              'costo_unitario': costo ?? 0,
              if (_loteCtrl.text.trim().isNotEmpty) 'numero_lote': _loteCtrl.text.trim(),
              if (_vencimientoCtrl.text.trim().isNotEmpty) 'vencimiento': _vencimientoCtrl.text.trim(),
              if (_identificadorCtrl.text.trim().isNotEmpty) 'identificador': _identificadorCtrl.text.trim(),
              if (_serieCtrl.text.trim().isNotEmpty) 'serie': _serieCtrl.text.trim(),
              if (_responsableCtrl.text.trim().isNotEmpty) 'responsable': _responsableCtrl.text.trim(),
              if (_condicionCtrl.text.trim().isNotEmpty) 'condicion': _condicionCtrl.text.trim(),
              if (_mantenimientoCtrl.text.trim().isNotEmpty) 'mantenimiento': _mantenimientoCtrl.text.trim(),
              if (_calibracionCtrl.text.trim().isNotEmpty) 'calibracion': _calibracionCtrl.text.trim(),
              if (_revisionCtrl.text.trim().isNotEmpty) 'revision': _revisionCtrl.text.trim(),
            },
          ],
        };
        final result = await repository.execute(
          InventoryFlowRepository.operationId(),
          'guardar_recepcion',
          data,
        );
        recepcionId = result['id'] as String?;
        if (mounted) setState(() => _draftId = recepcionId);
      }
      if (mode == 'validar' && recepcionId != null && mounted &&
          OrganizationRepository.current == original) {
        await repository.execute(
          InventoryFlowRepository.operationId(),
          'validar_recepcion',
          {'id': recepcionId},
        );
      }
      ref.invalidate(inventoryFlowRowsProvider);
      ref.invalidate(inventoryProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            mode == 'validar'
                ? 'Lote registrado y ubicado. Consulta las unidades en Existencias.'
                : 'Borrador guardado. Revisa y valida en Recepciones.',
          ),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (!isSimple &&
          e is PostgrestException &&
          (e.code == 'P0001' ||
              RegExp(r'^(22|23|42)').hasMatch(e.code ?? '') ||
              e.code == 'PGRST202')) {
        if (mounted) setState(() => _draftId = null);
      }
      if (mounted) setState(() => _error = 'Error al registrar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _canAdvance(InventoryItem? product) {
    final isSimple = ref.read(inventoryConsultationOnlyProvider);
    switch (_step) {
      case 0:
        return _productId != null;
      case 1:
        final qty = num.tryParse(_cantidadCtrl.text);
        if (isSimple) {
          return _providerCtrl.text.trim().isNotEmpty &&
              qty != null && qty > 0 &&
              (product?.requiereLote != true || _loteCtrl.text.trim().isNotEmpty) &&
              (product?.requiereVencimiento != true || _vencimientoCtrl.text.trim().isNotEmpty);
        }
        final cost = num.tryParse(_costoCtrl.text);
        return _providerCtrl.text.trim().isNotEmpty &&
            qty != null && qty > 0 &&
            cost != null && cost >= 0 &&
            _unidadCtrl.text.trim().isNotEmpty &&
            (product?.requiereLote != true || _loteCtrl.text.trim().isNotEmpty) &&
            (product?.requiereVencimiento != true || _vencimientoCtrl.text.trim().isNotEmpty) &&
            (product?.seguimientoIndividual != true ||
                (_identificadorCtrl.text.trim().isNotEmpty &&
                    _responsableCtrl.text.trim().isNotEmpty &&
                    _condicionCtrl.text.trim().isNotEmpty));
      case 2:
        return _shelfId != null;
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
    final product = _product(products);
    final shelf = _shelf(shelves);
    final incompatible = product != null &&
        shelf != null &&
        product.condiciones.any((c) => !shelf.condiciones.contains(c));

    final steps = [
      Step(
        title: const Text('Producto'),
        isActive: _step >= 0,
        state: _step > 0 && product != null ? StepState.complete : StepState.indexed,
        content: _StepContent(
          children: [
            if (qrTypes.isNotEmpty)
              OutlinedButton.icon(
                onPressed: _scanQr,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR de producto o lote'),
              ),
            if (_qrError != null && _step == 0) ...[
              const SizedBox(height: 8),
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
            ],
            const SizedBox(height: 12),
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
                _qrError = null;
                _loteCtrl.clear();
                _vencimientoCtrl.clear();
                for (final p in products) {
                  if (p.id == v) _unidadCtrl.text = p.unidadBase;
                }
              }),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _goCreateProduct,
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Crear producto nuevo'),
              ),
            ),
            if (product != null) ...[
              const SizedBox(height: 8),
              _ProductInfoCard(product: product),
            ],
          ],
        ),
      ),
      Step(
        title: const Text('Detalles del lote'),
        isActive: _step >= 1,
        state: _step > 1 ? StepState.complete : StepState.indexed,
        content: _StepContent(
          children: [
            TextField(
              controller: _providerCtrl,
              decoration: const InputDecoration(labelText: 'Proveedor *'),
            ),
            const SizedBox(height: 12),
            _DatePickerField(
              controller: _fechaCtrl,
              label: 'Fecha de ingreso',
              includeTime: true,
            ),
            if (product == null || !product.seguimientoIndividual) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _loteCtrl,
                decoration: InputDecoration(
                  labelText:
                      'Número de lote${product?.requiereLote == true ? ' *' : ''}',
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _cantidadCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Cantidad *'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _unidadCtrl,
                    decoration: const InputDecoration(labelText: 'Unidad'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _costoCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Costo unitario *'),
            ),
            if (product != null &&
                product.tipo != 'equipo' &&
                product.tipo != 'consumible') ...[
              const SizedBox(height: 12),
              _DatePickerField(
                controller: _vencimientoCtrl,
                label:
                    'Vencimiento${product.requiereVencimiento ? ' *' : ''}',
              ),
            ],
            if (product?.seguimientoIndividual == true) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _identificadorCtrl,
                decoration: const InputDecoration(labelText: 'Identificador *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _serieCtrl,
                decoration: const InputDecoration(labelText: 'Serie'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _responsableCtrl,
                decoration: const InputDecoration(labelText: 'Responsable *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _condicionCtrl,
                decoration: const InputDecoration(labelText: 'Condición *'),
              ),
              const SizedBox(height: 12),
              _DatePickerField(
                controller: _mantenimientoCtrl,
                label: 'Próximo mantenimiento',
              ),
              _DatePickerField(
                controller: _calibracionCtrl,
                label: 'Próxima calibración',
              ),
              _DatePickerField(
                controller: _revisionCtrl,
                label: 'Próxima revisión',
              ),
            ],
          ],
        ),
      ),
      Step(
        title: const Text('Ubicación'),
        isActive: _step >= 2,
        state: _step > 2 && shelf != null ? StepState.complete : StepState.indexed,
        content: _StepContent(
          children: [
            if (qrTypes.contains(InventoryQrType.estanteria)) ...[
              FilledButton.icon(
                onPressed: _scanShelf,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR de estantería'),
              ),
              const SizedBox(height: 12),
            ],
            if (_qrError != null && _step == 2) ...[
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
              const SizedBox(height: 8),
            ],
            DropdownButtonFormField<String>(
              key: ValueKey('shelf-$_shelfId'),
              initialValue: _shelfId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Estantería de destino *'),
              items: [
                for (final s in shelves.where((s) => s.isActive))
                  DropdownMenuItem(value: s.id, child: Text(s.codigo)),
              ],
              onChanged: (v) => setState(() {
                _shelfId = v;
                _qrError = null;
              }),
            ),
            if (shelf != null) ...[
              const SizedBox(height: 12),
              _ShelfInfoCard(shelf: shelf),
            ],
            if (incompatible) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: AppTheme.colors(context).warning, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'El producto requiere condiciones que esta estantería no tiene.',
                      style: TextStyle(color: AppTheme.colors(context).warning),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      Step(
        title: const Text('Confirmar'),
        isActive: _step >= 3,
        state: StepState.indexed,
        content: _StepContent(
          children: [
            if (_error != null) ...[
              Text(_error!, style: AppTheme.styles(context).qrErrorText),
              const SizedBox(height: 12),
            ],
            _SummaryCard(
              rows: [
                ('Producto', product?.displayName ?? '—'),
                ('Proveedor', _providerCtrl.text),
                ('Fecha', _fechaCtrl.text.split('T').first),
                if (_loteCtrl.text.isNotEmpty) ('Lote', _loteCtrl.text),
                ('Cantidad', '${_cantidadCtrl.text} ${_unidadCtrl.text}'),
                if (_vencimientoCtrl.text.isNotEmpty) ('Vencimiento', _vencimientoCtrl.text),
                ('Estantería', shelf?.codigo ?? '—'),
                if (incompatible) ('⚠ Aviso', 'Condiciones incompatibles'),
              ],
            ),
            const SizedBox(height: 20),
            if (_busy)
              const Center(child: CircularProgressIndicator())
            else ...[
              FilledButton(
                onPressed: () => _submit('validar'),
                child: const Text('Registrar y ubicar'),
              ),
              if (!isSimple) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => _submit('borrador'),
                  child: const Text('Guardar borrador'),
                ),
              ],
            ],
          ],
        ),
      ),
    ];

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: AppBar(title: const Text('Registrar lote')),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) {
          if (i < _step) setState(() => _step = i);
        },
        onStepContinue: _step < 3 && _canAdvance(product)
            ? () => setState(() => _step++)
            : null,
        onStepCancel:
            _step > 0 ? () => setState(() => _step--) : null,
        controlsBuilder: (context, details) {
          if (_step == 3) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                FilledButton(
                  onPressed: _canAdvance(product) ? details.onStepContinue : null,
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

class _DatePickerField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool includeTime;
  const _DatePickerField({
    required this.controller,
    required this.label,
    this.includeTime = false,
  });

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final date = DateTime.tryParse(value.text)?.toLocal();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            subtitle: Text(
              date == null
                  ? 'Seleccionar fecha'
                  : '${date.day.toString().padLeft(2, '0')}/'
                      '${date.month.toString().padLeft(2, '0')}/'
                      '${date.year}'
                      '${includeTime ? ' · ${TimeOfDay.fromDateTime(date).format(context)}' : ''}',
            ),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final initial = date ?? DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: initial,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100, 12, 31),
              );
              if (picked == null || !context.mounted) return;
              var result = picked;
              if (includeTime) {
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(initial),
                );
                if (time == null || !context.mounted) return;
                result = DateTime(
                  picked.year, picked.month, picked.day,
                  time.hour, time.minute,
                );
              }
              controller.text = includeTime
                  ? result.toUtc().toIso8601String()
                  : '${result.year}-${result.month.toString().padLeft(2, '0')}-${result.day.toString().padLeft(2, '0')}';
            },
          );
        },
      );
}

class _ProductInfoCard extends StatelessWidget {
  final InventoryItem product;
  const _ProductInfoCard({required this.product});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.displayName,
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                'Tipo: ${product.tipo} · Unidad: ${product.unidadBase}',
                style: AppTheme.styles(context).supportingText,
              ),
              if (product.requiereLote || product.requiereVencimiento)
                Text(
                  [
                    if (product.requiereLote) 'Requiere lote',
                    if (product.requiereVencimiento) 'Requiere vencimiento',
                    if (product.seguimientoIndividual) 'Seguimiento individual',
                  ].join(' · '),
                  style: AppTheme.styles(context).supportingText,
                ),
              if (product.condiciones.isNotEmpty)
                Text(
                  'Condiciones: ${product.condiciones.join(', ')}',
                  style: AppTheme.styles(context).supportingText,
                ),
            ],
          ),
        ),
      );
}

class _ShelfInfoCard extends StatelessWidget {
  final Shelf shelf;
  const _ShelfInfoCard({required this.shelf});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(shelf.codigo,
                  style: Theme.of(context).textTheme.titleSmall),
              if (shelf.condiciones.isNotEmpty)
                Text(
                  'Condiciones: ${shelf.condiciones.join(', ')}',
                  style: AppTheme.styles(context).supportingText,
                ),
              if (shelf.capacidad != null)
                Text(
                  'Capacidad: ${shelf.capacidad}',
                  style: AppTheme.styles(context).supportingText,
                ),
            ],
          ),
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
