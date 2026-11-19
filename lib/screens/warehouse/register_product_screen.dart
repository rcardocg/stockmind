/// ═════════════════════════════════════════════
/// FILE: register_product_screen.dart
/// PURPOSE: Configurar catálogo y requisitos, sin crear existencias duplicadas.
/// STATUS: READY
/// NEXT PHASE: Edición masiva de productos pendientes de revisión.
/// ═════════════════════════════════════════════
library;

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/inventory_item_model.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/inventory_flow_provider.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class RegisterProductScreen extends ConsumerStatefulWidget {
  final InventoryItem? item;
  const RegisterProductScreen({super.key, this.item});
  @override
  ConsumerState<RegisterProductScreen> createState() =>
      _RegisterProductScreenState();
}

class _RegisterProductScreenState extends ConsumerState<RegisterProductScreen> {
  late String _type = widget.item?.tipo ?? 'medicamento';
  late bool _lot = widget.item?.requiereLote ?? true;
  late bool _expiry = widget.item?.requiereVencimiento ?? true;
  late bool _individual = widget.item?.seguimientoIndividual ?? false;
  late final Map<String, TextEditingController> _fields = {
    'sku': TextEditingController(text: widget.item?.sku),
    'nombre': TextEditingController(text: widget.item?.nombre),
    'categoria': TextEditingController(text: widget.item?.categoria),
    'unidad_base': TextEditingController(
      text: widget.item?.unidadBase ?? 'unidad',
    ),
    'condiciones': TextEditingController(
      text: widget.item?.condiciones.join(', '),
    ),
    'espacio_unitario': TextEditingController(
      text: widget.item?.espacioUnitario?.toString(),
    ),
    'dias_alerta': TextEditingController(
      text: '${widget.item?.diasAlerta ?? 30}',
    ),
    'dias_reposicion': TextEditingController(
      text: '${widget.item?.diasReposicion ?? 0}',
    ),
    'stock_seguridad': TextEditingController(
      text: '${widget.item?.stockSeguridad ?? 0}',
    ),
    'stock_maximo': TextEditingController(
      text: widget.item?.stockMaximo?.toString(),
    ),
    'cobertura_dias': TextEditingController(
      text: '${widget.item?.coberturaDias ?? 30}',
    ),
    'criticidad': TextEditingController(
      text: '${widget.item?.criticidad ?? 1}',
    ),
  };
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final json = <String, dynamic>{
        'id': widget.item?.id ?? 'pending',
        'tipo': _type,
        'requiere_lote': _type == 'medicamento' || _lot,
        'requiere_vencimiento': ['equipo', 'consumible'].contains(_type)
            ? false
            : _type == 'medicamento' ||
                  _type == 'insumo_vencimiento' ||
                  _expiry,
        'seguimiento_individual': _type == 'equipo' || _individual,
        'is_active': widget.item?.isActive ?? true,
        for (final f in _fields.entries)
          f.key: f.key == 'condiciones'
              ? f.value.text
                    .split(',')
                    .map((v) => v.trim())
                    .where((v) => v.isNotEmpty)
                    .toList()
              : const [
                  'espacio_unitario',
                  'dias_alerta',
                  'dias_reposicion',
                  'stock_seguridad',
                  'stock_maximo',
                  'cobertura_dias',
                  'criticidad',
                ].contains(f.key)
              ? num.tryParse(f.value.text)
              : f.value.text.trim(),
      };
      if ((json['sku'] as String).isEmpty ||
          (json['unidad_base'] as String).isEmpty)
        throw ArgumentError('SKU y unidad base obligatorios');
      for (final key in [
        'dias_alerta',
        'dias_reposicion',
        'stock_seguridad',
        'cobertura_dias',
        'criticidad',
      ]) {
        if (json[key] == null)
          throw ArgumentError('Complete los parámetros numéricos');
      }
      for (final key in [
        'dias_alerta',
        'dias_reposicion',
        'cobertura_dias',
        'criticidad',
      ]) {
        final value = json[key] as num;
        if (!value.isFinite || value < 0 || value != value.roundToDouble()) {
          throw ArgumentError(
            'Los días y la criticidad deben ser números enteros positivos o cero',
          );
        }
        json[key] = value.toInt();
      }
      if ((json['criticidad'] as int) < 1 || (json['criticidad'] as int) > 5) {
        throw ArgumentError('La criticidad debe estar entre 1 y 5');
      }
      for (final key in [
        'espacio_unitario',
        'stock_seguridad',
        'stock_maximo',
      ]) {
        final value = json[key] as num?;
        if ((_fields[key]!.text.trim().isNotEmpty && value == null) ||
            (value != null && (!value.isFinite || value < 0))) {
          throw ArgumentError(
            'Revisa los valores de espacio y stock: deben ser números no negativos',
          );
        }
      }
      final item = InventoryItem.fromJson(json);
      if (widget.item == null) {
        await ref.read(inventoryProvider.notifier).addItem(item);
      } else {
        await ref.read(inventoryProvider.notifier).updateItem(item);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: _fields[key],
      keyboardType:
          [
            'sku',
            'nombre',
            'categoria',
            'unidad_base',
            'condiciones',
          ].contains(key)
          ? TextInputType.text
          : const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: const {
          'sku': 'Código / SKU',
          'nombre': 'Nombre del producto',
          'categoria': 'Categoría (opcional)',
          'unidad_base': 'Unidad de medida',
          'condiciones': 'Condiciones de almacenamiento (separadas por coma)',
          'espacio_unitario': 'Espacio por unidad (opcional)',
          'dias_alerta': 'Alerta de vencimiento (días)',
          'dias_reposicion': 'Tiempo de reposición (días)',
          'stock_seguridad': 'Stock de seguridad',
          'stock_maximo': 'Stock máximo (opcional)',
          'cobertura_dias': 'Cobertura objetivo (días)',
          'criticidad': 'Criticidad clínica (1 a 5)',
        }[key],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ApplicationScaffold(
    module: AppModule.warehouse,
    appBar: AppBar(
      title: Text(
        widget.item == null ? 'Registrar producto' : 'Configurar producto',
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.formMaxWidth),
        child: ListView(
          padding: AppTheme.pagePadding,
          children: [
            if (ref.watch(inventoryConsultationOnlyProvider))
              const Text(
                'En esta fase puedes consultar productos existentes y sus QR. El registro y la edición del catálogo quedan pendientes.',
              ),
            const Text(
              'Primero guarda el producto. En Recibir productos registra proveedor, fecha, cantidad y lote.',
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Tipo de producto'),
              items: [
                for (final entry in const {
                  'pendiente_revision': 'Pendiente de revisión',
                  'medicamento': 'Medicamento',
                  'insumo_vencimiento': 'Insumo con vencimiento',
                  'consumible': 'Consumible sin vencimiento',
                  'equipo': 'Equipo reutilizable',
                }.entries)
                  DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _type = v!;
                _lot = _type == 'medicamento';
                _expiry = ['medicamento', 'insumo_vencimiento'].contains(_type);
                _individual = _type == 'equipo';
              }),
            ),
            for (final key in ['sku', 'nombre', 'categoria', 'unidad_base'])
              _field(key),
            ExpansionTile(
              title: const Text('Opciones de almacenamiento y reposición'),
              children: [
                CheckboxListTile(
                  value: _type == 'medicamento' || _lot,
                  onChanged: _type == 'medicamento'
                      ? null
                      : (v) => setState(() => _lot = v!),
                  title: const Text('Requiere lote'),
                ),
                CheckboxListTile(
                  value: ['equipo', 'consumible'].contains(_type)
                      ? false
                      : _expiry,
                  onChanged:
                      [
                        'medicamento',
                        'insumo_vencimiento',
                        'equipo',
                        'consumible',
                      ].contains(_type)
                      ? null
                      : (v) => setState(() => _expiry = v!),
                  title: const Text('Requiere vencimiento'),
                ),
                CheckboxListTile(
                  value: _type == 'equipo' || _individual,
                  onChanged: _type == 'equipo'
                      ? null
                      : (v) => setState(() => _individual = v!),
                  title: const Text('Seguimiento individual'),
                ),
                for (final key in _fields.keys.where(
                  (key) => ![
                    'sku',
                    'nombre',
                    'categoria',
                    'unidad_base',
                  ].contains(key),
                ))
                  _field(key),
              ],
            ),
            if (_error != null)
              Text(_error!, style: AppTheme.styles(context).qrErrorText),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || ref.watch(inventoryConsultationOnlyProvider)
                  ? null
                  : _save,
              child: Text(_saving ? 'Guardando…' : 'Guardar producto'),
            ),
          ],
        ),
      ),
    ),
  );
}
