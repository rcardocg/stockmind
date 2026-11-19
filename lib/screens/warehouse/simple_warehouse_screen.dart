import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../repositories/inventory_flow_repository.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/simple_warehouse_repository.dart';
import '../../widgets/custom_app_bar.dart';

String _dateLabel(dynamic value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return 'No registrado';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} '
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

const _types = {
  'medicamento': 'Medicamento',
  'insumo_vencimiento': 'Insumo con vencimiento',
  'consumible': 'Consumible',
  'equipo': 'Equipo',
};

class SimpleWarehouseScreen extends ConsumerStatefulWidget {
  final int initialTab;
  const SimpleWarehouseScreen({super.key, this.initialTab = 0});
  @override
  ConsumerState<SimpleWarehouseScreen> createState() =>
      _SimpleWarehouseScreenState();
}

class _SimpleWarehouseScreenState extends ConsumerState<SimpleWarehouseScreen> {
  bool _busy = false;
  bool _editing = false;
  String? _error;

  Future<void> _send() async {
    final request = ref.read(pendingSimpleWarehouseProvider);
    if (_busy || request == null) return;
    final command = request.command;
    final original = OrganizationRepository.current;
    if (original?.empresaId != request.context.empresaId ||
        original?.sucursalId != request.context.sucursalId ||
        Supabase.instance.client.auth.currentUser?.id != request.user) {
      setState(
        () => _error = 'Vuelve a la cuenta y sucursal de la operación pendiente para reintentar.',
      );
      return;
    }
    final notifier = ref.read(pendingSimpleWarehouseProvider.notifier);
    final repository = ref.read(simpleWarehouseRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.call(command.action, data: command.data, id: command.id);
      notifier.state = null;
      container.invalidate(simpleWarehouseProvider);
      container.invalidate(inventoryProvider);
      container.invalidate(lotsProvider);
      container.invalidate(shelvesProvider);
      if (mounted && OrganizationRepository.current == original) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Guardado correctamente. Las operaciones futuras quedan pendientes.',
            ),
          ),
        );
      }
    } catch (e) {
      if (e is PostgrestException &&
          (RegExp(r'^(22|23|42)').hasMatch(e.code ?? '') ||
              e.code == 'P0001' ||
              e.code == 'PGRST202')) {
        notifier.state = null;
      }
      if (mounted)
        setState(() => _error = OrganizationRepository.describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _form(
    String action,
    Map<String, dynamic> snapshot, {
    Map<String, dynamic>? product,
  }) async {
    if (_busy || _editing || ref.read(pendingSimpleWarehouseProvider) != null)
      return;
    setState(() => _editing = true);
    final original = OrganizationRepository.current;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          _WarehouseForm(action: action, snapshot: snapshot, product: product),
    );
    if (mounted) setState(() => _editing = false);
    if (!mounted || data == null || OrganizationRepository.current != original)
      return;
    ref.read(pendingSimpleWarehouseProvider.notifier).state = (
      context: original!,
      user: Supabase.instance.client.auth.currentUser?.id,
      command: (
        id: InventoryFlowRepository.operationId(),
        action: action,
        data: data,
      ),
    );
    await _send();
  }

  Future<void> _execute(
    Map<String, dynamic> movement, {
    bool cancel = false,
  }) async {
    if (_busy || _editing || ref.read(pendingSimpleWarehouseProvider) != null)
      return;
    setState(() => _editing = true);
    final original = OrganizationRepository.current;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          cancel
              ? 'Cancelar operación pendiente'
              : 'Ejecutar operación pendiente',
        ),
        content: Text(
          '${movement['tipo']} · ${movement['cantidad']} unidades\n${movement['motivo']}\n${cancel ? 'Se cancelará sin modificar cantidades.' : 'Se actualizarán las cantidades del inventario.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              cancel ? 'Confirmar cancelación' : 'Confirmar ejecución',
            ),
          ),
        ],
      ),
    );
    if (mounted) setState(() => _editing = false);
    if (!mounted ||
        confirmed != true ||
        OrganizationRepository.current != original)
      return;
    ref.read(pendingSimpleWarehouseProvider.notifier).state = (
      context: original!,
      user: Supabase.instance.client.auth.currentUser?.id,
      command: (
        id: InventoryFlowRepository.operationId(),
        action: cancel ? 'cancelar' : 'ejecutar',
        data: {'id': movement['id']},
      ),
    );
    await _send();
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingSimpleWarehouseProvider);
    final locked = _busy || _editing || pending != null;
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab,
      child: ApplicationScaffold(
        module: AppModule.warehouse,
        appBar: const CustomAppBar(title: 'Almacén', role: UserRole.WAREHOUSE),
        body: ClinicalContent(
          child: Column(
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: AppTheme.pagePadding,
                  child: Text(
                    _error!,
                    style: AppTheme.styles(context).qrErrorText,
                  ),
                ),
              if (pending != null && !_busy)
                TextButton(
                  onPressed: _send,
                  child: const Text('Reintentar la misma operación'),
                ),
              const TabBar(
                tabs: [
                  Tab(text: 'Productos'),
                  Tab(text: 'Lotes'),
                  Tab(text: 'Operaciones'),
                ],
              ),
              Expanded(
                child: ref
                    .watch(simpleWarehouseProvider)
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => ListView(
                        padding: AppTheme.pagePadding,
                        children: [
                          const Text(
                            'No se pudo cargar el almacén. Si falta warehouse_simple, ejecuta primero el SQL de configuración entregado.',
                          ),
                          Text(OrganizationRepository.describeError(e)),
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(simpleWarehouseProvider),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                      data: (data) {
                        final products = List<Map<String, dynamic>>.from(
                          data['productos'],
                        );
                        final lots = List<Map<String, dynamic>>.from(
                          data['lotes'],
                        );
                        final locations = List<Map<String, dynamic>>.from(
                          data['ubicaciones'],
                        );
                        String productName(dynamic id) =>
                            products
                                    .where((p) => p['id'] == id)
                                    .firstOrNull?['nombre']
                                as String? ??
                            '$id';
                        String locationName(dynamic id) =>
                            locations
                                    .where((s) => s['id'] == id)
                                    .firstOrNull?['codigo']
                                as String? ??
                            '—';
                        Widget page(List<Widget> children) => RefreshIndicator(
                          onRefresh: () async {
                            ref.invalidate(simpleWarehouseProvider);
                            await ref.read(simpleWarehouseProvider.future);
                          },
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: AppTheme.pagePadding,
                            children: children,
                          ),
                        );
                        return TabBarView(
                          children: [
                            page([
                              const Text(
                                '1. Registra el producto. 2. Ingresa su lote con proveedor y cantidad.',
                              ),
                              FilledButton.icon(
                                onPressed: locked
                                    ? null
                                    : () => _form('producto', data),
                                icon: const Icon(Icons.add),
                                label: const Text('Registrar producto'),
                              ),
                              for (final p in products)
                                ListTile(
                                  title: Text('${p['nombre'] ?? p['sku']}'),
                                  subtitle: Text(
                                    '${p['sku']} · ${_types[p['tipo']] ?? 'Pendiente de clasificar'} · ${p['unidad_base'] ?? 'unidad'}',
                                  ),
                                  trailing: IconButton(
                                    tooltip: 'Editar producto',
                                    onPressed: locked
                                        ? null
                                        : () => _form(
                                            'producto',
                                            data,
                                            product: p,
                                          ),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                ),
                              TextButton(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  RouteNames.INVENTORY_QR,
                                ),
                                child: const Text('Consultar etiquetas QR'),
                              ),
                            ]),
                            page([
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton(
                                    onPressed: locked
                                        ? null
                                        : () => _form('ingreso', data),
                                    child: const Text('Ingresar lote'),
                                  ),
                                  OutlinedButton(
                                    onPressed: locked
                                        ? null
                                        : () => _form('ubicacion', data),
                                    child: const Text('Crear ubicación'),
                                  ),
                                ],
                              ),
                              if (lots.isEmpty)
                                const ListTile(
                                  title: Text('Sin lotes en esta sucursal'),
                                ),
                              for (final l in lots)
                                Card(
                                  child: ExpansionTile(
                                    title: Text(
                                      '${productName(l['id_producto'])} · ${l['numero_lote']}',
                                    ),
                                    subtitle: Text(
                                      '${l['cantidad'] ?? 'Cantidad por verificar'} ${products.where((p) => p['id'] == l['id_producto']).firstOrNull?['unidad_base'] ?? ''} · ${locationName(l['id_estanteria'])}',
                                    ),
                                    children: [
                                      ListTile(
                                        title: Text(
                                          'Proveedor: ${l['proveedor'] ?? 'Por verificar'}',
                                        ),
                                        subtitle: Text(
                                          'Vencimiento: ${l['fecha_vencimiento'] ?? 'No aplica / por verificar'}\n${l['especificaciones'] ?? ''}\n${l['condiciones_almacenamiento'] ?? ''}',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ]),
                            page([
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton(
                                    onPressed: locked
                                        ? null
                                        : () => _form('salida', data),
                                    child: const Text('Registrar salida'),
                                  ),
                                  OutlinedButton(
                                    onPressed: locked
                                        ? null
                                        : () => _form('traslado', data),
                                    child: const Text('Trasladar lote'),
                                  ),
                                ],
                              ),
                              const Text(
                                'Las operaciones futuras se guardan pendientes y se ejecutan al confirmar. No reservan cantidades.',
                              ),
                              for (final m in List<Map<String, dynamic>>.from(
                                data['movimientos'],
                              ))
                                Card(
                                  child: ListTile(
                                    title: Text(
                                      '${m['tipo']} · ${m['cantidad']} · ${m['estado']}',
                                    ),
                                    subtitle: Text(
                                      '${productName(lots.where((l) => l['id'] == m['lote_id']).firstOrNull?['id_producto'])}\n${_dateLabel(m['fecha_operacion'])}\n${locationName(m['origen_id'])} → ${locationName(m['destino_id'])}\n${m['motivo']}\n${m['especificaciones'] ?? ''}',
                                    ),
                                    trailing: m['estado'] == 'pendiente'
                                        ? Wrap(
                                            children: [
                                              IconButton(
                                                tooltip: 'Ejecutar operación',
                                                onPressed: locked
                                                    ? null
                                                    : () => _execute(m),
                                                icon: const Icon(
                                                  Icons.play_arrow,
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: 'Cancelar operación',
                                                onPressed: locked
                                                    ? null
                                                    : () => _execute(
                                                        m,
                                                        cancel: true,
                                                      ),
                                                icon: const Icon(Icons.close),
                                              ),
                                            ],
                                          )
                                        : null,
                                  ),
                                ),
                            ]),
                          ],
                        );
                      },
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarehouseForm extends StatefulWidget {
  final String action;
  final Map<String, dynamic> snapshot;
  final Map<String, dynamic>? product;
  const _WarehouseForm({
    required this.action,
    required this.snapshot,
    this.product,
  });
  @override
  State<_WarehouseForm> createState() => _WarehouseFormState();
}

class _WarehouseFormState extends State<_WarehouseForm> {
  final _form = GlobalKey<FormState>();
  late final _fields = {
    for (final k in [
      'sku',
      'nombre',
      'categoria',
      'unidad_base',
      'codigo',
      'proveedor',
      'numero_lote',
      'cantidad',
      'especificaciones',
      'condiciones_almacenamiento',
      'motivo',
    ])
      k: TextEditingController(
        text: '${widget.product?[k] ?? (k == 'unidad_base' ? 'unidad' : '')}',
      ),
  };
  late String? _type = _types.containsKey(widget.product?['tipo'])
      ? widget.product!['tipo'] as String
      : null;
  String? _product, _lot, _destination;
  DateTime _date = DateTime.now();
  DateTime? _expiry;
  String? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String label, {bool required = true}) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: _fields[key],
      decoration: InputDecoration(labelText: label),
      keyboardType: key == 'cantidad'
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: ['especificaciones', 'condiciones_almacenamiento'].contains(key)
          ? 2
          : 1,
      validator: (v) => required && (v == null || v.trim().isEmpty)
          ? 'Completa este campo'
          : null,
    ),
  );

  Widget _dropdown(
    String label,
    String? selected,
    Iterable<Map<String, dynamic>> rows,
    String Function(Map<String, dynamic>) name,
    ValueChanged<String?> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$selected'),
    initialValue: selected,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final r in rows)
        DropdownMenuItem(
          value: r['id'] as String,
          child: Text(name(r), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: change,
    validator: (v) => v == null ? 'Selecciona una opción' : null,
  );

  Future<void> _pickDate({bool expiry = false}) async {
    final initial = expiry ? _expiry ?? DateTime.now() : _date;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (!mounted || date == null) return;
    if (expiry) {
      setState(() => _expiry = date);
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (mounted && time != null)
      setState(
        () => _date = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final action = widget.action;
    final data = <String, dynamic>{};
    if (action == 'producto') {
      data.addAll({
        for (final k in ['sku', 'nombre', 'categoria', 'unidad_base'])
          k: _fields[k]!.text.trim(),
        'tipo': _type,
        if (widget.product != null) 'id': widget.product!['id'],
      });
    } else if (action == 'ubicacion') {
      data['codigo'] = _fields['codigo']!.text.trim();
    } else {
      final quantity = num.tryParse(_fields['cantidad']!.text.trim());
      if (quantity == null || !quantity.isFinite || quantity <= 0) {
        setState(() => _error = 'Introduce una cantidad positiva.');
        return;
      }
      if (action != 'ingreso') {
        final lot = List<Map<String, dynamic>>.from(widget.snapshot['lotes'])
            .where((l) => l['id'] == _lot)
            .firstOrNull;
        if (lot == null || quantity > (lot['cantidad'] as num? ?? 0)) {
          setState(
            () => _error = 'La cantidad supera las existencias del lote.',
          );
          return;
        }
      }
      if (action == 'ingreso' && _type == 'equipo' && quantity != 1) {
        setState(
          () => _error = 'Registra cada equipo por separado con cantidad 1.',
        );
        return;
      }
      if (action == 'ingreso' &&
          ['medicamento', 'insumo_vencimiento'].contains(_type) &&
          (_expiry == null || !_expiry!.isAfter(_date))) {
        setState(
          () => _error = 'Selecciona un vencimiento posterior al ingreso.',
        );
        return;
      }
      data.addAll({
        'cantidad': quantity,
        'fecha': _date.toUtc().toIso8601String(),
        'motivo': _fields['motivo']!.text.trim(),
        'especificaciones': _fields['especificaciones']!.text.trim(),
      });
      if (action == 'ingreso') {
        data.addAll({
          'producto_id': _product,
          'destino_id': _destination,
          for (final k in [
            'proveedor',
            'numero_lote',
            'condiciones_almacenamiento',
          ])
            k: _fields[k]!.text.trim(),
          'vencimiento': _expiry?.toUtc().toIso8601String(),
        });
      } else {
        data['lote_id'] = _lot;
        if (action == 'traslado') data['destino_id'] = _destination;
      }
    }
    Navigator.pop(context, data);
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final products = List<Map<String, dynamic>>.from(
      widget.snapshot['productos'],
    );
    final locations = List<Map<String, dynamic>>.from(
      widget.snapshot['ubicaciones'],
    ).where((s) => s['is_active'] == true);
    final lots = List<Map<String, dynamic>>.from(widget.snapshot['lotes'])
        .where((l) => (l['cantidad'] as num? ?? 0) > 0);
    String productName(dynamic id) =>
        products.where((p) => p['id'] == id).firstOrNull?['nombre']
            as String? ??
        '$id';
    return AlertDialog(
      title: Text(
        const {
          'producto': 'Registrar producto',
          'ubicacion': 'Crear ubicación',
          'ingreso': 'Ingresar lote',
          'salida': 'Registrar salida',
          'traslado': 'Trasladar lote',
        }[action]!,
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (action == 'producto') ...[
                  _field('sku', 'Código / SKU'),
                  _field('nombre', 'Nombre del producto'),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _type,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de producto',
                    ),
                    validator: (v) =>
                        v == null ? 'Selecciona el tipo de producto' : null,
                    items: [
                      for (final t in _types.entries)
                        DropdownMenuItem(
                          value: t.key,
                          child: Text(t.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _type = v!),
                  ),
                  _field('unidad_base', 'Unidad de medida'),
                  _field('categoria', 'Categoría (opcional)', required: false),
                ] else if (action == 'ubicacion')
                  _field('codigo', 'Código de ubicación')
                else ...[
                  if (action == 'ingreso') ...[
                    _dropdown(
                      'Producto',
                      _product,
                      products.where(
                        (p) =>
                            p['is_active'] == true &&
                            _types.containsKey(p['tipo']),
                      ),
                      (p) =>
                          '${p['nombre'] ?? p['sku']} · ${_types[p['tipo']]} · ${p['unidad_base']}',
                      (v) => setState(() {
                        _product = v;
                        _type =
                            products.firstWhere((p) => p['id'] == v)['tipo']
                                as String;
                        _expiry = null;
                      }),
                    ),
                    _field('proveedor', 'Proveedor'),
                    _field(
                      'numero_lote',
                      _type == 'equipo'
                          ? 'Serie / referencia del equipo'
                          : 'Referencia del lote',
                    ),
                  ] else ...[
                    _dropdown(
                      'Lote a mover',
                      _lot,
                      lots,
                      (l) =>
                          '${productName(l['id_producto'])} · ${l['numero_lote']} · ${l['cantidad']} ${products.where((p) => p['id'] == l['id_producto']).firstOrNull?['unidad_base'] ?? ''}',
                      (v) => setState(() {
                        _lot = v;
                        _destination = null;
                      }),
                    ),
                    if (_lot != null)
                      Text(
                        'Proveedor: ${lots.firstWhere((l) => l['id'] == _lot)['proveedor'] ?? 'Por verificar'}\n${lots.firstWhere((l) => l['id'] == _lot)['especificaciones'] ?? ''}',
                      ),
                  ],
                  _field(
                    'cantidad',
                    'Cantidad en unidad de medida del producto',
                  ),
                  if (action != 'salida')
                    _dropdown(
                      'Ubicación de destino',
                      _destination,
                      locations.where(
                        (s) =>
                            action != 'traslado' ||
                            s['id'] !=
                                lots
                                    .where((l) => l['id'] == _lot)
                                    .firstOrNull?['id_estanteria'],
                      ),
                      (s) => '${s['codigo']}',
                      (v) => setState(() => _destination = v),
                    ),
                  ListTile(
                    title: const Text('Fecha y hora de operación'),
                    subtitle: Text(
                      '${_date.day}/${_date.month}/${_date.year} · ${TimeOfDay.fromDateTime(_date).format(context)}',
                    ),
                    trailing: const Icon(Icons.calendar_month),
                    onTap: _pickDate,
                  ),
                  if (action == 'ingreso' &&
                      ['medicamento', 'insumo_vencimiento'].contains(_type))
                    ListTile(
                      title: const Text('Vencimiento obligatorio'),
                      subtitle: Text(
                        _expiry == null
                            ? 'Seleccionar fecha'
                            : '${_expiry!.day}/${_expiry!.month}/${_expiry!.year}',
                      ),
                      trailing: const Icon(Icons.calendar_month),
                      onTap: () => _pickDate(expiry: true),
                    ),
                  _field('motivo', 'Motivo de la operación'),
                  _field(
                    'especificaciones',
                    _type == 'equipo' && action == 'ingreso'
                        ? 'Serie y especificaciones del equipo'
                        : 'Especificaciones / observaciones (opcional)',
                    required: _type == 'equipo' && action == 'ingreso',
                  ),
                  if (action == 'ingreso')
                    _field(
                      'condiciones_almacenamiento',
                      'Condiciones de almacenamiento (opcional)',
                      required: false,
                    ),
                  const Text(
                    'Al guardar se actualiza el inventario si la fecha ya llegó. Una fecha futura deja la operación pendiente de ejecución.',
                  ),
                ],
                if (_error != null)
                  Text(_error!, style: AppTheme.styles(context).qrErrorText),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
