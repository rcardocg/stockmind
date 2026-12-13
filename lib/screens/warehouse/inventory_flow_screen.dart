/// ═════════════════════════════════════════════
/// FILE: inventory_flow_screen.dart
/// PURPOSE: Recepción, almacenamiento, traslado e historial sobre una única fuente.
/// STATUS: READY
/// NEXT PHASE: Paginación y filtros avanzados del historial.
/// ═════════════════════════════════════════════
library;

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/inventory_qr.dart';
import '../../widgets/inventory_qr_reader.dart';
import '../../repositories/organization_repository.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/inventory_item_model.dart';
import '../../models/shelf_model.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../repositories/inventory_flow_repository.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class InventoryFlowScreen extends ConsumerStatefulWidget {
  final int initialTab;
  final InventoryQr? initialQr;
  final String? initialOperation;
  const InventoryFlowScreen({
    super.key,
    this.initialTab = 0,
    this.initialQr,
    this.initialOperation,
  });
  @override
  ConsumerState<InventoryFlowScreen> createState() =>
      _InventoryFlowScreenState();
}

class _InventoryFlowScreenState extends ConsumerState<InventoryFlowScreen> {
  bool _busy = false;
  bool _confirming = false;
  @override
  void initState() {
    super.initState();
    if (widget.initialQr != null)
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final original = OrganizationRepository.current;
          await Future.wait([
            ref.read(inventoryProvider.future),
            ref.read(shelvesProvider.future),
          ]);
          final data = await ref
              .read(inventoryFlowRepositoryProvider)
              .resolveQr(widget.initialQr!);
          if (!mounted || OrganizationRepository.current != original) return;
          if (!(data['qr_tipos'] as List).contains(widget.initialQr!.type.key))
            throw const FormatException('Este tipo QR ya no está habilitado.');
          final seed = inventoryQrFields(
            widget.initialQr!,
            Map<String, dynamic>.from(data['registro']),
          );
          if (widget.initialOperation == 'ingreso') {
            await _receipt(seed: seed);
          } else {
            await _outgoing(
              transfer: widget.initialOperation == 'traslado',
              seed: seed,
              stockRows: List<Map<String, dynamic>>.from(data['existencias']),
            );
          }
        } catch (e) {
          if (mounted)
            setState(() => _error = 'No se pudo preparar la operación QR: $e');
        }
      });
  }

  String? _error;
  // Retain the exact command on uncertain network outcomes. Never regenerate on retry.
  InventoryCommand? get _pending => ref.read(pendingInventoryCommandProvider);
  set _pending(InventoryCommand? value) =>
      ref.read(pendingInventoryCommandProvider.notifier).state = value;

  String _product(String? id) {
    for (final p
        in ref.read(inventoryProvider).valueOrNull ?? <InventoryItem>[]) {
      if (p.id == id) return p.displayName;
    }
    return id ?? 'Sin producto';
  }

  String _shelf(String? id) {
    for (final s in ref.read(shelvesProvider).valueOrNull ?? <Shelf>[]) {
      if (s.id == id) return s.codigo;
    }
    return id ?? '—';
  }

  String _storageDetails(String? id) {
    Shelf? shelf;
    for (final s in ref.read(shelvesProvider).valueOrNull ?? <Shelf>[]) {
      if (s.id == id) shelf = s;
    }
    if (shelf == null) return 'Sin ubicación física';
    final products =
        ref.read(inventoryProvider).valueOrNull ?? <InventoryItem>[];
    num occupied = 0;
    bool measured = true;
    for (final position
        in ref
                .read(inventoryFlowRowsProvider('stock_inventario'))
                .valueOrNull ??
            <Map<String, dynamic>>[]) {
      if (position['ubicacion_id'] != id ||
          position['estado'] == 'transito' ||
          (position['cantidad'] as num) == 0)
        continue;
      InventoryItem? product;
      for (final p in products) {
        if (p.id == position['producto_id']) product = p;
      }
      if (product?.espacioUnitario == null) {
        measured = false;
      } else {
        occupied += (position['cantidad'] as num) * product!.espacioUnitario!;
      }
    }
    return 'Condiciones: ${shelf.condiciones.isEmpty ? 'Sin requisitos especiales' : shelf.condiciones.join(', ')}\nOcupación: ${measured ? occupied : 'Sin medir'} / ${shelf.capacidad ?? 'Capacidad sin medir'}';
  }

  Future<void> _run(String action, Map<String, dynamic> data) async {
    if (!mounted || _busy || _confirming || _pending != null) return;
    final original = OrganizationRepository.current;
    _confirming = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar operación de inventario'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_actionLabel(action)),
              if (data['producto_id'] != null)
                Text('Producto: ${_product(data['producto_id'])}'),
              if (data['origen_id'] != null)
                Text('Origen: ${_shelf(data['origen_id'])}'),
              if (data['destino_id'] != null)
                Text('Destino: ${_shelf(data['destino_id'])}'),
              if (data['cantidad'] != null)
                Text('Cantidad: ${data['cantidad']}'),
              if (data['existencia_id'] != null)
                const Text('Se operará sobre la existencia seleccionada.'),
              if (data['proveedor'] != null)
                Text('Proveedor: ${data['proveedor']}'),
              if (data['fecha'] != null)
                Text(
                  'Fecha de operación: ${DateTime.parse(data['fecha']).toLocal()}',
                ),
              if (data['motivo'] != null) Text('Motivo: ${data['motivo']}'),
              for (final line in (data['lineas'] as List? ?? []))
                Text(
                  '${_product(line['producto_id'])} · ${line['cantidad'] ?? 'Sin cantidad'} ${line['unidad'] ?? ''} · ${_shelf(line['ubicacion_id'])}\nLote: ${line['numero_lote'] ?? 'No aplica'} · Vence: ${line['vencimiento'] ?? 'No aplica'}',
                ),
              const SizedBox(height: 12),
              Text(
                action == 'crear_traslado' || action == 'guardar_recepcion'
                    ? 'Se guardará un borrador; las existencias no cambian hasta validar o despachar.'
                    : 'Se validarán permisos y existencias antes de guardar. La operación y su auditoría se registran juntas.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar operación'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (!mounted ||
        confirmed != true ||
        OrganizationRepository.current != original)
      return;
    _pending = (
      id: InventoryFlowRepository.operationId(),
      action: action,
      data: data,
    );
    await _retry();
  }

  Future<void> _retry() async {
    final command = _pending;
    if (_busy || command == null) return;
    final pendingNotifier = ref.read(pendingInventoryCommandProvider.notifier);
    final repository = ref.read(inventoryFlowRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.execute(command.id, command.action, command.data);
      pendingNotifier.state = null;
      container.invalidate(inventoryFlowRowsProvider);
      container.invalidate(lotsProvider);
      container.invalidate(inventoryProvider);
      if (!mounted) return;
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              const {
                    'guardar_recepcion':
                        'Borrador guardado. Siguiente paso: revisar y validar.',
                    'validar_recepcion': 'Recepción validada. Consulta las unidades en Existencias.',
                    'crear_traslado': 'Traslado preparado. Siguiente paso: despachar en Traslados.',
                    'despachar_traslado': 'Unidades en tránsito. Siguiente paso: confirmar recepción.',
                    'recibir_traslado': 'Recepción registrada. Revisa si quedan unidades pendientes.',
                  }[command.action] ??
                  'Operación registrada',
            ),
          ),
        );
    } catch (e) {
      // A database rejection rolls back the command; transport failures remain retryable.
      if (e is PostgrestException &&
          (e.code == 'P0001' ||
              RegExp(r'^(22|23|42)').hasMatch(e.code ?? '') ||
              e.code == 'PGRST202')) {
        pendingNotifier.state = null;
      }
      if (mounted) setState(() => _error = 'No se confirmó la operación: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _locked => _busy || _confirming || _pending != null;

  Future<Map<String, String>?> _fields(
    String title,
    Map<String, String> labels, {
    Map<String, String> values = const {},
  }) async {
    final controllers = {
      for (final k in labels.keys)
        k: TextEditingController(text: values[k] ?? ''),
    };
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in labels.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: controllers[entry.key],
                      decoration: InputDecoration(labelText: entry.value),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              for (final e in controllers.entries) e.key: e.value.text.trim(),
            }),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    // Dialog closing animation may still use controllers; dispose after it finishes.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final c in controllers.values) {
      c.dispose();
    }
    return result;
  }

  Future<void> _receipt({
    Map<String, dynamic>? receipt,
    Map<String, dynamic>? seed,
  }) async {
    try {
      final products = await ref.read(inventoryProvider.future);
      final shelves = await ref.read(shelvesProvider.future);
      final lines = receipt == null
          ? <Map<String, dynamic>>[]
          : (await ref
                    .read(inventoryFlowRepositoryProvider)
                    .rows('recepcion_lineas'))
                .where((l) => l['recepcion_id'] == receipt['id'])
                .toList();
      if (!mounted) return;
      final orders = await ref
          .read(inventoryFlowRepositoryProvider)
          .rows('pedidos_inventario');
      if (!mounted) return;
      final data = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ReceiptDialog(
          orders: orders,
          products: products,
          shelves: shelves,
          receipt: receipt,
          seed: seed,
          lines: lines,
        ),
      );
      if (data != null) await _run('guardar_recepcion', data);
    } catch (e) {
      if (mounted)
        setState(() => _error = 'No se pudo cargar el documento: $e');
    }
  }

  Future<void> _outgoing({
    bool transfer = false,
    Map<String, dynamic>? seed,
    List<Map<String, dynamic>>? stockRows,
  }) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _OutgoingDialog(
        products: ref.read(inventoryProvider).valueOrNull ?? [],
        shelves: ref.read(shelvesProvider).valueOrNull ?? [],
        stock:
            stockRows ??
            ref
                .read(inventoryFlowRowsProvider('stock_inventario'))
                .valueOrNull ??
            [],
        transfer: transfer,
        seed: seed,
      ),
    );
    if (data != null) await _run(transfer ? 'crear_traslado' : 'salida', data);
  }

  Widget _list(
    String table,
    Widget Function(Map<String, dynamic>) tile, {
    String emptyMessage = 'Sin registros',
  }) {
    return ref
        .watch(inventoryFlowRowsProvider(table))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              ListTile(
                title: const Text('No se pudo cargar el flujo'),
                subtitle: Text('$e'),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(inventoryFlowRowsProvider(table)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
          data: (rows) {
            final sorted = [...rows];
            sorted.sort(
              (a, b) => '${b['creado_en'] ?? b['solicitado_en'] ?? ''}'
                  .compareTo('${a['creado_en'] ?? a['solicitado_en'] ?? ''}'),
            );
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(inventoryFlowRowsProvider(table));
                await ref.read(inventoryFlowRowsProvider(table).future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppTheme.pagePadding,
                children: sorted.isEmpty
                    ? [ListTile(title: Text(emptyMessage))]
                    : sorted.map(tile).toList(),
              ),
            );
          },
        );
  }

  Widget _guidance(String title, String description) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.styles(context).sectionTitle),
          const SizedBox(height: 4),
          Text(description, style: AppTheme.styles(context).supportingText),
        ],
      ),
    ),
  );

  Widget _legacy() {
    final pending =
        ref
            .watch(lotsProvider)
            .valueOrNull
            ?.where((l) => l.revisionPendiente)
            .toList() ??
        [];
    if (pending.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      title: Text('${pending.length} lotes históricos para revisión'),
      subtitle: const Text(
        'Cantidades desconocidas; no forman parte del stock disponible',
      ),
      children: [
        SizedBox(
          height: 180,
          child: ListView(
            children: [
              for (final lot in pending)
                ListTile(
                  title: Text(
                    '${_product(lot.idProducto)} · ${lot.numeroLote}',
                  ),
                  trailing: TextButton(
                    onPressed: _locked
                        ? null
                        : () async {
                            final data = await _fields(
                              'Revisar datos documentales del lote',
                              {
                                'vencimiento': 'Vencimiento verificado (ISO 8601, si aplica)',
                                'motivo': 'Evidencia / motivo de revisión',
                              },
                              values: {
                                'vencimiento':
                                    lot.fechaVencimiento?.toIso8601String() ??
                                    '',
                              },
                            );
                            if (data != null)
                              await _run('revisar_lote', {
                                'id': lot.id,
                                ...data,
                              });
                          },
                    child: const Text('Revisar'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _receipts() => Column(
    children: [
      _guidance(
        'Recibir → revisar → ubicar',
        'Guarda la recepción como borrador. Revisa los datos y la ubicación; «Validar y ubicar» incorpora las unidades al inventario.',
      ),
      Padding(
        padding: AppTheme.pagePadding,
        child: FilledButton.icon(
          onPressed: _locked ? null : () => _receipt(),
          icon: const Icon(Icons.add),
          label: const Text('Recibir productos'),
        ),
      ),
      _legacy(),
      Expanded(
        child: _list(
          'recepciones',
          (r) => Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(
                    '${r['proveedor'] ?? 'Proveedor pendiente'} · ${r['estado'] == 'borrador' ? 'Por revisar' : r['estado']}',
                  ),
                  subtitle: Text(
                    '${r['fecha'] ?? 'Fecha pendiente'}\n${r['estado'] == 'borrador' ? 'Aún no suma existencias. Completa los datos antes de validar.' : 'Unidades incorporadas al inventario; la disponibilidad depende de su estado.'}',
                  ),
                ),
                if (r['estado'] == 'borrador')
                  Wrap(
                    spacing: 12,
                    children: [
                      TextButton(
                        onPressed: _locked ? null : () => _receipt(receipt: r),
                        child: const Text('Revisar y completar'),
                      ),
                      FilledButton(
                        onPressed: _locked
                            ? null
                            : () => _run('validar_recepcion', {'id': r['id']}),
                        child: const Text('Validar y ubicar'),
                      ),
                    ],
                  ),
                if (r['estado'] != 'borrador')
                  Builder(
                    builder: (context) => TextButton(
                      onPressed: () =>
                          DefaultTabController.of(context).animateTo(1),
                      child: const Text('Ver existencias'),
                    ),
                  ),
                ExpansionTile(
                  title: const Text('Detalle de recepción'),
                  children: [
                    ListTile(
                      subtitle: Text(
                        'Responsable: ${r['creado_por']}\nMotivo: ${r['motivo'] ?? 'Con pedido'}\nRecepción: ${r['id']}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          emptyMessage: 'Sin recepciones. Usa «Recibir productos» para registrar la primera.',
        ),
      ),
    ],
  );

  Future<void> _stockAction(String action, Map<String, dynamic> s) async {
    if (action == 'actualizar_equipo') {
      final data = await _fields(
        'Registrar revisión del equipo',
        {
          'condicion': 'Condición verificada',
          'responsable': 'Responsable',
          'mantenimiento': 'Próximo mantenimiento (AAAA-MM-DD)',
          'calibracion': 'Próxima calibración (AAAA-MM-DD)',
          'revision': 'Próxima revisión (AAAA-MM-DD)',
          'motivo': 'Motivo / intervención realizada',
        },
        values: {
          for (final key in [
            'condicion',
            'responsable',
            'mantenimiento',
            'calibracion',
            'revision',
          ])
            key: '${s[key] ?? ''}',
        },
      );
      if (data != null) await _run(action, {'existencia_id': s['id'], ...data});
      return;
    }
    if (action == 'editar_lote') {
      final data = await _fields(
        'Editar datos del lote',
        {
          'numero_lote': 'Número / referencia del lote',
          'fecha_vencimiento': 'Vencimiento (AAAA-MM-DD, vacío = sin vencimiento)',
          'condiciones': 'Condiciones de almacenamiento',
        },
        values: {
          'numero_lote': s['numero_lote']?.toString() ?? '',
          'fecha_vencimiento': s['vencimiento']?.toString() ?? '',
          'condiciones': '',
        },
      );
      if (data == null) return;
      final lote = data['numero_lote']!.trim();
      if (lote.isEmpty) {
        setState(() => _error = 'El número de lote no puede estar vacío.');
        return;
      }
      final exp = data['fecha_vencimiento']!.trim();
      if (exp.isNotEmpty && DateTime.tryParse(exp) == null) {
        setState(() => _error = 'Fecha de vencimiento inválida. Usa formato AAAA-MM-DD.');
        return;
      }
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await ref.read(inventoryFlowRepositoryProvider).updateLotMetadata(
          s['lote_id'] as String,
          numeroLote: lote,
          fechaVencimiento: exp.isEmpty ? null : exp,
          condicionesAlmacenamiento: data['condiciones']!.trim().isEmpty
              ? null
              : data['condiciones']!.trim(),
        );
        ref.invalidate(inventoryFlowRowsProvider);
        ref.invalidate(lotsProvider);
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Datos del lote actualizados.')),
          );
      } catch (e) {
        if (mounted) setState(() => _error = 'No se pudo actualizar el lote: $e');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (action == 'bloquear_lote' || action == 'desbloquear_lote') {
      final data = await _fields(
        action == 'bloquear_lote'
            ? 'Bloquear todas las existencias del lote'
            : 'Revisar y desbloquear lote',
        {'motivo': 'Motivo y resultado de revisión'},
      );
      if (data != null)
        await _run('bloquear_lote', {
          'id': s['lote_id'],
          'motivo': data['motivo'],
          'bloqueado': action == 'bloquear_lote',
        });
      return;
    }
    final values = await _fields(
      _actionLabel(action),
      {
        'cantidad': 'Cantidad en ${s['unidad_base']}',
        'motivo': 'Motivo de la operación / revisión',
        if (action == 'asignar') 'responsable': 'Responsable del equipo',
        if (action == 'devolucion' || action == 'ajuste_positivo')
          'destino': 'Código de ubicación de recepción',
      },
      values: {'cantidad': '${s['cantidad']}'},
    );
    if (values == null) return;
    final quantity = num.tryParse(values['cantidad'] ?? '');
    String? destination;
    if (values.containsKey('destino')) {
      for (final shelf in ref.read(shelvesProvider).valueOrNull ?? <Shelf>[]) {
        if (shelf.codigo == values['destino']) destination = shelf.id;
      }
      if (destination == null) {
        setState(() => _error = 'Seleccione un código de ubicación existente');
        return;
      }
    }
    await _run(action, {
      'existencia_id': s['id'],
      'linea_id': s['linea_id'],
      'cantidad': quantity,
      'motivo': values['motivo'],
      if (destination != null) 'destino_id': destination,
      if (values.containsKey('responsable'))
        'responsable': values['responsable'],
    });
  }

  String _actionLabel(String action) =>
      const {
        'guardar_recepcion': 'Guardar recepción en borrador',
        'validar_recepcion': 'Validar recepción y ubicar existencias',
        'crear_traslado': 'Guardar traslado en borrador',
        'despachar_traslado': 'Despachar traslado',
        'recibir_traslado': 'Confirmar recepción de traslado',
        'resolver_diferencia': 'Resolver diferencia de traslado',
        'cancelar_traslado': 'Cancelar traslado',
        'salida': 'Registrar retiro de inventario',
        'revisar_lote': 'Revisar lote histórico',
        'reservar': 'Reservar',
        'liberar_reserva': 'Liberar reserva',
        'bloquear': 'Bloquear',
        'revisar': 'Revisar y liberar',
        'asignar': 'Asignar equipo',
        'devolver_equipo': 'Devolver equipo a revisión',
        'devolucion': 'Devolución a cuarentena',
        'bloquear_lote': 'Bloquear lote completo',
        'desbloquear_lote': 'Revisar y desbloquear lote',
        'actualizar_equipo': 'Actualizar condición y mantenimiento',
        'ajuste_positivo': 'Ajuste positivo a revisión',
        'editar_lote': 'Editar datos del lote',
      }[action] ??
      action;

  Widget _storage() => Column(
    children: [
      _guidance(
        'Existencias por ubicación',
        'Disponible es lo que puedes despachar. Abre el detalle para consultar origen, costos o revisar unidades retenidas.',
      ),
      Padding(
        padding: AppTheme.pagePadding,
        child: Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: _locked ? null : () => _outgoing(),
              child: const Text('Registrar salida'),
            ),
          ],
        ),
      ),
      Expanded(
        child: _list('stock_inventario', (s) {
          final quantity = (s['cantidad'] as num?) ?? 0;
          final available = (s['disponible'] as num?) ?? 0;
          final actions = <String>[
            if (available > 0) ...[
              'reservar',
              'bloquear',
              if (s['identificador'] != null) 'asignar',
            ],
            if (quantity > 0 && s['estado'] == 'reservado') 'liberar_reserva',
            if (quantity > 0 &&
                ['cuarentena', 'bloqueado'].contains(s['estado']))
              'revisar',
            if (quantity > 0 && s['estado'] == 'asignado') 'devolver_equipo',
            if (s['lote_id'] != null) ...['editar_lote', 'bloquear_lote', 'desbloquear_lote'],
            if (quantity > 0 && s['identificador'] != null) 'actualizar_equipo',
            'ajuste_positivo',
          ];
          return Card(
            child: ExpansionTile(
              key: PageStorageKey(s['id']),
              title: Text(
                '${_product(s['producto_id'] as String?)} · ${_shelf(s['ubicacion_id'] as String?)}',
              ),
              subtitle: Text(
                'Disponible: $available de $quantity ${s['unidad_base']} · ${s['estado']}'
                '${s['vencido'] == true ? ' · VENCIDO' : ''}'
                '${s['alerta_vencimiento'] == true ? ' · PRÓXIMO A VENCER' : ''}'
                '\n${s['identificador'] != null ? 'Equipo: ${s['identificador']}' : 'Lote: ${s['numero_lote'] ?? 'No aplica'}'}'
                '${s['vencimiento'] != null ? ' · Vence: ${s['vencimiento']}' : ''}',
              ),
              children: [
                ListTile(
                  title: const Text('Origen y almacenamiento'),
                  subtitle: Text(
                    'Proveedor: ${s['proveedor']} · Recibido: ${s['fecha_recepcion']}\n'
                    'Recepción: ${s['recepcion_id']}\n'
                    '${_storageDetails(s['ubicacion_id'] as String?)}\n'
                    'Costo unitario: ${s['costo_unitario']} · Valor: ${quantity * (s['costo_unitario'] as num)}',
                  ),
                ),
                if (s['identificador'] != null)
                  ListTile(
                    title: const Text('Seguimiento del equipo'),
                    subtitle: Text(
                      'Identificador: ${s['identificador']} · Serie: ${s['serie'] ?? '—'}\n'
                      'Responsable: ${s['responsable'] ?? '—'} · Condición: ${s['condicion'] ?? '—'}\n'
                      'Mantenimiento: ${s['mantenimiento'] ?? '—'} · Calibración: ${s['calibracion'] ?? '—'} · Revisión: ${s['revision'] ?? '—'}',
                    ),
                  ),
                PopupMenuButton<String>(
                  enabled: !_locked,
                  tooltip: 'Acciones sobre esta existencia',
                  onSelected: (a) => _stockAction(a, s),
                  itemBuilder: (_) => [
                    for (final a in actions)
                      PopupMenuItem(value: a, child: Text(_actionLabel(a))),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Reservar, revisar y otras acciones'),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    ],
  );

  Future<void> _transferAction(String action, Map<String, dynamic> t) async {
    final values = await _fields(
      {
        'despachar_traslado': 'Despachar y poner en tránsito',
        'recibir_traslado': 'Confirmar cantidad recibida',
        'resolver_diferencia': 'Resolver unidades pendientes',
        'cancelar_traslado': t['estado'] == 'borrador'
            ? 'Cancelar borrador'
            : 'Confirmar retorno al origen, a cuarentena',
      }[action]!,
      {
        if (action != 'despachar_traslado' && action != 'cancelar_traslado')
          'cantidad': 'Cantidad que se recibe o resuelve',
        'motivo': 'Motivo / observaciones',
        if (action == 'resolver_diferencia')
          'resolucion': 'Resolución: baja o retorno',
      },
    );
    if (values != null)
      await _run(action, {
        'id': t['id'],
        ...values,
        if (values.containsKey('cantidad'))
          'cantidad': num.tryParse(values['cantidad']!),
      });
  }

  Widget _transfers() => Column(
    children: [
      _guidance(
        'Preparar → despachar → recibir',
        'El borrador no mueve unidades. Al despachar quedan en tránsito; al confirmar la cantidad recibida se incorporan al destino.',
      ),
      Padding(
        padding: AppTheme.pagePadding,
        child: FilledButton.icon(
          onPressed: _locked ? null : () => _outgoing(transfer: true),
          icon: const Icon(Icons.local_shipping_outlined),
          label: const Text('Preparar traslado'),
        ),
      ),
      Expanded(
        child: _list(
          'traslados',
          (t) => Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(
                    '${_product(t['producto_id'] as String?)} · ${t['estado']}',
                  ),
                  subtitle: Text(
                    '${_shelf(t['origen_id'] as String?)} → ${_shelf(t['destino_id'] as String?)}\nCantidad solicitada: ${t['cantidad']}\nTransporte: ${t['transporte'] ?? '—'} · Embalaje: ${t['embalaje'] ?? '—'}\nRefrigeración: ${t['refrigeracion'] ?? 'No aplica'} · Costo: ${t['costo']} (${t['base_costo'] ?? 'Sin costo compartido'})\n${t['motivo']}',
                  ),
                ),
                ref
                    .watch(inventoryFlowRowsProvider('traslado_lineas'))
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => Text('No se pudo cargar el detalle: $e'),
                      data: (lines) => Column(
                        children: [
                          for (final l in lines.where(
                            (l) => l['traslado_id'] == t['id'],
                          ))
                            ListTile(
                              title: Text(
                                'Enviado: ${l['enviado']} · Recibido: ${l['recibido']}',
                              ),
                              subtitle: Text(
                                'Pendiente: ${(l['enviado'] as num) - (l['recibido'] as num) - (l['diferencia'] as num)} · Diferencia resuelta: ${l['diferencia']} · ${l['resolucion'] ?? 'Sin diferencias resueltas'}',
                              ),
                            ),
                        ],
                      ),
                    ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (t['estado'] == 'borrador')
                      TextButton(
                        onPressed: _locked
                            ? null
                            : () => _transferAction('despachar_traslado', t),
                        child: const Text('Despachar'),
                      ),
                    if (['transito', 'parcial'].contains(t['estado'])) ...[
                      TextButton(
                        onPressed: _locked
                            ? null
                            : () => _transferAction('recibir_traslado', t),
                        child: const Text('Confirmar recepción'),
                      ),
                      TextButton(
                        onPressed: _locked
                            ? null
                            : () => _transferAction('resolver_diferencia', t),
                        child: const Text('Resolver diferencia'),
                      ),
                    ],
                    if (['borrador', 'transito'].contains(t['estado']))
                      TextButton(
                        onPressed: _locked
                            ? null
                            : () => _transferAction('cancelar_traslado', t),
                        child: const Text('Cancelar traslado'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Future<void> _showAudit(String id) async {
    try {
      final rows = await ref
          .read(inventoryFlowRepositoryProvider)
          .auditForOperation(id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Auditoría de la operación'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final row in rows)
                    ListTile(
                      title: Text('${row['accion']} · ${row['entidad']}'),
                      subtitle: Text(
                        '${row['created_at']} · ${row['actor_auth_id']}\n${row['descripcion'] ?? ''}\n${_changes(row)}',
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Volver'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted)
        setState(() => _error = 'No se pudo cargar la auditoría: $e');
    }
  }

  String _changes(Map<String, dynamic> row) {
    final before = (row['valor_anterior'] as Map?) ?? {};
    final after = (row['valor_nuevo'] as Map?) ?? {};
    return {...before.keys, ...after.keys}
        .where((k) => before[k].toString() != after[k].toString())
        .map((k) => '$k: ${before[k] ?? '—'} → ${after[k] ?? '—'}')
        .join('\n');
  }

  Future<void> _return(Map<String, dynamic> movement) async {
    final data = await _fields('Devolución para revisión', {
      'cantidad': 'Cantidad devuelta',
      'motivo': 'Motivo',
      'destino': 'Código de ubicación para revisión',
    });
    if (data == null) return;
    String? destination;
    for (final s in ref.read(shelvesProvider).valueOrNull ?? <Shelf>[]) {
      if (s.codigo == data['destino']) destination = s.id;
    }
    if (destination == null) {
      setState(() => _error = 'Ubicación no encontrada');
      return;
    }
    await _run('devolucion', {
      'movimiento_id': movement['id'],
      'linea_id': movement['linea_id'],
      'cantidad': num.tryParse(data['cantidad']!),
      'destino_id': destination,
      'motivo': data['motivo'],
    });
  }

  Widget _history() => _list(
    'movimientos_inventario',
    (m) => Card(
      child: ListTile(
        onTap: m['operacion_id'] == null
            ? null
            : () => _showAudit(m['operacion_id'] as String),
        title: Text(
          '${m['tipo'] ?? 'Registro antiguo para revisión'} · ${m['cantidad'] ?? 'Cantidad desconocida'}',
        ),
        subtitle: Text(
          '${m['solicitado_en']} · ${m['motivo']}\n'
          'Origen: ${_shelf(m['origen_id'] as String?)} · Destino: ${_shelf(m['destino_id'] as String?)}\n'
          'Responsable: ${m['ejecutado_por'] ?? m['solicitado_por']}\n'
          'Operación: ${m['operacion_id'] ?? 'Antigua'} · Auditoría: ${m['audit_id'] ?? 'Pendiente de revisión'}\n'
          'Recepción/línea: ${m['linea_id'] ?? 'Sin origen verificable'} · Lote: ${m['lote_id'] ?? 'No aplica'}',
        ),
        trailing: ['venta', 'consumo'].contains(m['tipo'])
            ? IconButton(
                tooltip: 'Registrar devolución para revisión',
                onPressed: _locked ? null : () => _return(m),
                icon: const Icon(Icons.assignment_return_outlined),
              )
            : null,
      ),
    ),
  );

  Future<void> _order(Map<String, dynamic> product) async {
    final data = await _fields(
      'Confirmar pedido',
      {
        'proveedor': 'Proveedor',
        'cantidad': 'Cantidad confirmada en unidad base',
        'llegada_estimada': 'Llegada estimada (AAAA-MM-DD)',
      },
      values: {'cantidad': '${product['recomendacion_previa'] ?? ''}'},
    );
    if (data != null)
      await _run('confirmar_pedido', {
        'producto_id': product['producto_id'],
        ...data,
        'cantidad': num.tryParse(data['cantidad']!),
      });
  }

  Future<void> _orders() async {
    try {
      final rows = await ref
          .read(inventoryFlowRepositoryProvider)
          .rows('pedidos_inventario');
      if (!mounted) return;
      final id = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pedidos confirmados'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final o in rows.where(
                    (o) => o['estado'] == 'confirmado',
                  ))
                    ListTile(
                      title: Text(
                        '${_product(o['producto_id'] as String?)} · ${o['proveedor']}',
                      ),
                      subtitle: Text(
                        'Pendiente: ${(o['cantidad'] as num) - (o['recibido'] as num)} · Llega: ${o['llegada_estimada'] ?? 'Por confirmar'}',
                      ),
                      trailing: TextButton(
                        onPressed: () => Navigator.pop(context, o['id']),
                        child: const Text('Cancelar pedido'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Volver'),
            ),
          ],
        ),
      );
      if (id != null) await _run('cancelar_pedido', {'id': id});
    } catch (e) {
      if (mounted)
        setState(() => _error = 'No se pudo cargar el documento: $e');
    }
  }

  Widget _replenishment() => Column(
    children: [
      TextButton(
        onPressed: _locked ? null : _orders,
        child: const Text('Gestionar pedidos confirmados'),
      ),
      Expanded(
        child: _list(
          'reposicion_inventario',
          (r) => Card(
            child: ListTile(
              title: Text(_product(r['producto_id'] as String?)),
              trailing: IconButton(
                tooltip: 'Confirmar pedido',
                onPressed: _locked ? null : () => _order(r),
                icon: const Icon(Icons.add_shopping_cart),
              ),
              subtitle: Text(
                'Utilizable al reponer: ${r['utilizable']} · Disponible hoy: ${r['disponible']}\n'
                'Pedidos confirmados: ${r['pedidos_confirmados']} · Reservas excluidas: ${r['reservas']}\n'
                'Consumo diario (90 días): ${r['consumo_diario']} · Punto de pedido: ${r['punto_pedido']}\n'
                'Cantidad preliminar: ${r['recomendacion_previa'] ?? 'Revisar clasificación, capacidad o equipo individual'}\n'
                'Rotación (90 días): ${r['rotacion_90_dias'] ?? 'No aplica'} · Salidas: ${r['salidas_90_dias']}\n'
                'Capacidad libre: ${r['capacidad_disponible'] ?? 'Pendiente de medir'}\n'
                'Prioridad: ${r['prioridad'] ?? 'No aplica'}\n${r['revision_requerida']}',
              ),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (ref.watch(inventoryConsultationOnlyProvider)) {
      return ApplicationScaffold(
        module: AppModule.warehouse,
        appBar: AppBar(title: const Text('Almacén')),
        body: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: SingleChildScrollView(
            padding: AppTheme.pagePadding,
            child: Text(OrganizationRepository.consultationNotice),
          ),
        ),
      );
    }
    ref.watch(pendingInventoryCommandProvider);
    ref.watch(lotsProvider);
    ref.watch(inventoryProvider);
    ref.watch(shelvesProvider);
    ref.watch(inventoryFlowRowsProvider('stock_inventario'));
    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTab,
      child: ApplicationScaffold(
        module: AppModule.warehouse,
        // Inputs live in dialogs, which handle keyboard insets themselves.
        // Keep the background tab headers from overflowing behind those dialogs.
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: const Text('Almacén'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Recepciones'),
              Tab(text: 'Existencias'),
              Tab(text: 'Traslados'),
              Tab(text: 'Historial'),
              Tab(text: 'Reposición'),
            ],
          ),
        ),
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
              if (_pending != null && !_busy)
                TextButton(
                  onPressed: _retry,
                  child: const Text('Reintentar la misma operación'),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    _receipts(),
                    _storage(),
                    _transfers(),
                    _history(),
                    _replenishment(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptDialog extends StatefulWidget {
  final List<InventoryItem> products;
  final List<Shelf> shelves;
  final Map<String, dynamic>? receipt;
  final Map<String, dynamic>? seed;
  final List<Map<String, dynamic>> lines;
  final List<Map<String, dynamic>> orders;
  const _ReceiptDialog({
    required this.products,
    required this.shelves,
    this.receipt,
    this.seed,
    required this.lines,
    required this.orders,
  });
  @override
  State<_ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<_ReceiptDialog> {
  @override
  void initState() {
    super.initState();
    if (widget.seed != null)
      WidgetsBinding.instance.addPostFrameCallback((_) => _line());
  }

  late final List<Map<String, dynamic>> _lines = [
    for (final l in widget.lines) Map.of(l),
  ];
  late final _provider = TextEditingController(
    text: widget.receipt?['proveedor'] as String?,
  );
  late final _date = TextEditingController(
    text:
        widget.receipt?['fecha'] as String? ??
        DateTime.now().toUtc().toIso8601String(),
  );
  late final _reason = TextEditingController(
    text: widget.receipt?['motivo'] as String?,
  );
  late final _order = TextEditingController(
    text: widget.receipt?['pedido_id'] as String?,
  );
  late final _shared = TextEditingController(
    text:
        '${widget.lines.fold<num>(0, (sum, l) => sum + ((l['costo_compartido'] as num?) ?? 0))}',
  );
  String? _error;
  late String? _base = widget.lines.isEmpty
      ? null
      : widget.lines.first['base_costo'] as String?;
  @override
  void dispose() {
    _provider.dispose();
    _date.dispose();
    _reason.dispose();
    _order.dispose();
    _shared.dispose();
    super.dispose();
  }

  Future<void> _line({int? index}) async {
    final line = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ReceiptLineDialog(
        products: widget.products,
        shelves: widget.shelves,
        initial: index == null ? widget.seed : _lines[index],
      ),
    );
    if (line != null)
      setState(() {
        if (index == null) {
          _lines.add(line);
        } else {
          _lines[index] = line;
        }
      });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Recepción en borrador'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'El borrador no aumenta stock. Complete los requisitos antes de validar y ubicar.',
            ),
            _OperationDateField(
              controller: _date,
              label: 'Fecha y hora de operación',
              includeTime: true,
            ),
            const Text(
              'Puedes guardar una recepción prevista. Valida cuando los productos hayan llegado.',
            ),
            for (final f in [
              (_provider, 'Proveedor *'),
              (_reason, 'Motivo de ingreso (obligatorio sin pedido)'),
            ])
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: f.$1,
                  decoration: InputDecoration(labelText: f.$2),
                ),
              ),
            DropdownButtonFormField<String>(
              initialValue: _order.text.isEmpty ? null : _order.text,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Pedido confirmado (opcional)',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Sin pedido previo'),
                ),
                for (final order in widget.orders.where(
                  (o) => o['estado'] == 'confirmado' || o['id'] == _order.text,
                ))
                  DropdownMenuItem(
                    value: order['id'] as String,
                    child: Text(
                      '${order['proveedor']} · Pendiente: ${(order['cantidad'] as num) - (order['recibido'] as num)}',
                    ),
                  ),
              ],
              onChanged: (v) {
                _order.text = v ?? '';
              },
            ),
            for (var i = 0; i < _lines.length; i++)
              ListTile(
                title: Text(
                  '${widget.products.where((p) => p.id == _lines[i]['producto_id']).firstOrNull?.displayName ?? 'Producto pendiente'} · ${_lines[i]['cantidad'] ?? 'Cantidad pendiente'} ${_lines[i]['unidad'] ?? ''}',
                ),
                subtitle: Text(
                  '${_lines[i]['numero_lote'] ?? _lines[i]['identificador'] ?? 'Sin lote / identificador'}',
                ),
                onTap: () => _line(index: i),
                trailing: IconButton(
                  tooltip: 'Quitar línea del borrador',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _lines.removeAt(i)),
                ),
              ),
            if (widget.products.isEmpty)
              const Text(
                'Primero registra un producto en el catálogo para poder recibirlo.',
              ),
            TextButton.icon(
              onPressed: widget.products.isEmpty ? null : () => _line(),
              icon: const Icon(Icons.add),
              label: const Text('Agregar producto / equipo individual'),
            ),
            if (_error != null)
              Text(_error!, style: AppTheme.styles(context).qrErrorText),
            ExpansionTile(
              initiallyExpanded: (num.tryParse(_shared.text) ?? 0) > 0,
              title: const Text('Costos compartidos (si aplica)'),
              children: [
                TextField(
                  controller: _shared,
                  decoration: const InputDecoration(
                    labelText: 'Costo compartido de recepción',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _base,
                  decoration: const InputDecoration(
                    labelText: 'Base de distribución de costos',
                  ),
                  items: [
                    for (final b in ['peso', 'volumen', 'espacio'])
                      DropdownMenuItem(value: b, child: Text(b)),
                  ],
                  onChanged: (v) => _base = v,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: () {
          final cost = num.tryParse(_shared.text.trim());
          if (_provider.text.trim().isEmpty ||
              _lines.isEmpty ||
              (_order.text.isEmpty && _reason.text.trim().isEmpty) ||
              DateTime.tryParse(_date.text) == null ||
              cost == null ||
              !cost.isFinite ||
              cost < 0 ||
              (cost > 0 && _base == null)) {
            setState(
              () => _error = 'Completa proveedor, fecha, productos y motivo si no hay pedido. Revisa los costos compartidos y su base.',
            );
            return;
          }
          Navigator.pop(context, {
            if (widget.receipt != null) 'id': widget.receipt!['id'],
            'proveedor': _provider.text.trim(),
            'fecha': DateTime.parse(_date.text).toUtc().toIso8601String(),
            'motivo': _reason.text.trim(),
            'pedido_id': _order.text.trim(),
            'lineas': _lines,
            'costo_compartido': cost,
            'base_costo': _base,
          });
        },
        child: const Text('Guardar borrador'),
      ),
    ],
  );
}

class _ReceiptLineDialog extends ConsumerStatefulWidget {
  final List<InventoryItem> products;
  final List<Shelf> shelves;
  final Map<String, dynamic>? initial;
  const _ReceiptLineDialog({
    required this.products,
    required this.shelves,
    this.initial,
  });
  @override
  ConsumerState<_ReceiptLineDialog> createState() => _ReceiptLineDialogState();
}

class _ReceiptLineDialogState extends ConsumerState<_ReceiptLineDialog> {
  late String? _product = widget.initial?['producto_id'] as String?;
  late String? _shelf = widget.initial?['ubicacion_id'] as String?;
  late final Map<String, TextEditingController> _fields = {
    for (final key in [
      'cantidad',
      'unidad',
      'factor',
      'costo_unitario',
      'numero_lote',
      'vencimiento',
      'identificador',
      'serie',
      'responsable',
      'condicion',
      'mantenimiento',
      'calibracion',
      'revision',
      'peso_base',
    ])
      key: TextEditingController(
        text:
            '${widget.initial?[key] ?? (key == 'factor'
                    ? '1'
                    : key == 'unidad'
                    ? widget.products.where((p) => p.id == widget.initial?['producto_id']).firstOrNull?.unidadBase ?? ''
                    : '')}',
      ),
  };
  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  String? _qrError;
  Future<void> _scanLine() async {
    try {
      final selection = await readInventoryQr(context, ref);
      if (selection == null || !mounted) return;
      final record = Map<String, dynamic>.from(selection.data['registro']);
      if (selection.qr.type == InventoryQrType.lote &&
          (record['revision_pendiente'] == true || record['bloqueado'] == true))
        throw const FormatException(
          'El lote requiere revisión o está bloqueado.',
        );
      final seed = inventoryQrFields(selection.qr, record);
      setState(() {
        _qrError = null;
        if (seed['producto_id'] != null) {
          _product = seed['producto_id'];
          _fields['numero_lote']!.text = '${seed['numero_lote'] ?? ''}';
          _fields['vencimiento']!.text = '${seed['vencimiento'] ?? ''}';
          _fields['unidad']!.text =
              widget.products
                  .where((p) => p.id == _product)
                  .firstOrNull
                  ?.unidadBase ??
              '';
        }
        if (seed['ubicacion_id'] != null) _shelf = seed['ubicacion_id'];
      });
    } catch (e) {
      if (mounted)
        setState(() => _qrError = 'No se pudo seleccionar el QR: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    InventoryItem? product;
    for (final p in widget.products) {
      if (p.id == _product) product = p;
    }
    final labels = {
      'cantidad': 'Cantidad recibida',
      'unidad': 'Unidad recibida',
      'factor': 'Unidades base por unidad recibida',
      'costo_unitario': 'Costo por unidad recibida',
      'numero_lote':
          'Lote${product?.requiereLote == true ? ' obligatorio' : ' cuando corresponda'}',
      if (product?.tipo != 'equipo' && product?.tipo != 'consumible')
        'vencimiento':
            'Vencimiento${product?.requiereVencimiento == true ? ' obligatorio' : ' cuando corresponda'}',
      if (product?.seguimientoIndividual == true) ...{
        'identificador': 'Identificador individual',
        'serie': 'Serie si existe',
        'responsable': 'Responsable',
        'condicion': 'Condición',
        'mantenimiento': 'Próximo mantenimiento (AAAA-MM-DD)',
        'calibracion': 'Próxima calibración (AAAA-MM-DD)',
        'revision': 'Próxima revisión (AAAA-MM-DD)',
      },
      'peso_base': 'Peso / volumen / espacio total de esta línea (para costos)',
    };
    return AlertDialog(
      title: const Text('Producto de la recepción'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((ref.watch(inventoryQrTypesProvider).valueOrNull ?? {})
                  .isNotEmpty)
                OutlinedButton.icon(
                  onPressed: _scanLine,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Escanear producto, lote o ubicación'),
                ),
              if (_qrError != null)
                Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
              DropdownButtonFormField<String>(
                key: ValueKey('product-$_product'),
                initialValue: _product,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Producto'),
                items: [
                  for (final p in widget.products)
                    DropdownMenuItem(
                      value: p.id,
                      child: Text('${p.displayName} (${p.tipo})'),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _product = v;
                  _qrError = null;
                  for (final p in widget.products) {
                    if (p.id == v) _fields['unidad']!.text = p.unidadBase;
                  }
                  for (final key in [
                    'vencimiento',
                    'numero_lote',
                    'identificador',
                    'serie',
                    'responsable',
                    'condicion',
                    'mantenimiento',
                    'calibracion',
                    'revision',
                  ]) {
                    _fields[key]!.clear();
                  }
                  _fields['factor']!.text = '1';
                }),
              ),
              for (final f in labels.entries.where(
                (f) => !['factor', 'peso_base'].contains(f.key),
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child:
                      [
                        'vencimiento',
                        'mantenimiento',
                        'calibracion',
                        'revision',
                      ].contains(f.key)
                      ? _OperationDateField(
                          controller: _fields[f.key]!,
                          label: f.value,
                        )
                      : TextField(
                          controller: _fields[f.key],
                          keyboardType:
                              ['cantidad', 'costo_unitario'].contains(f.key)
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                )
                              : TextInputType.text,
                          decoration: InputDecoration(labelText: f.value),
                        ),
                ),
              ExpansionTile(
                title: const Text(
                  'Conversión de unidades y distribución de costos',
                ),
                children: [
                  for (final key in ['factor', 'peso_base'])
                    TextField(
                      controller: _fields[key],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(labelText: labels[key]),
                    ),
                ],
              ),
              DropdownButtonFormField<String>(
                key: ValueKey('shelf-$_shelf'),
                initialValue: _shelf,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Ubicación compatible',
                ),
                items: [
                  for (final s in widget.shelves.where((s) => s.isActive))
                    DropdownMenuItem(value: s.id, child: Text(s.codigo)),
                ],
                onChanged: (v) => setState(() {
                  _shelf = v;
                  _qrError = null;
                }),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: _product == null
              ? null
              : () {
                  final quantity = num.tryParse(_fields['cantidad']!.text);
                  final factor = num.tryParse(_fields['factor']!.text);
                  final cost = num.tryParse(_fields['costo_unitario']!.text);
                  final expiry = _fields['vencimiento']!.text.trim();
                  final weightText = _fields['peso_base']!.text.trim();
                  final weight = num.tryParse(weightText);
                  if (product == null ||
                      product.tipo == 'pendiente_revision' ||
                      !product.isActive ||
                      quantity == null ||
                      !quantity.isFinite ||
                      quantity <= 0 ||
                      factor == null ||
                      !factor.isFinite ||
                      factor <= 0 ||
                      cost == null ||
                      !cost.isFinite ||
                      cost < 0 ||
                      _fields['unidad']!.text.trim().isEmpty ||
                      _shelf == null ||
                      (_fields['unidad']!.text.trim() == product.unidadBase &&
                          factor != 1) ||
                      (product.requiereLote &&
                          _fields['numero_lote']!.text.trim().isEmpty) ||
                      (product.requiereVencimiento && expiry.isEmpty) ||
                      (expiry.isNotEmpty &&
                          DateTime.tryParse(expiry) == null) ||
                      (weightText.isNotEmpty &&
                          (weight == null ||
                              !weight.isFinite ||
                              weight <= 0)) ||
                      (product.seguimientoIndividual &&
                          (quantity * factor != 1 ||
                              [
                                'identificador',
                                'responsable',
                                'condicion',
                              ].any((k) => _fields[k]!.text.trim().isEmpty)))) {
                    setState(
                      () => _qrError = 'Revisa cantidad, unidad, costo, ubicación y requisitos del lote o equipo. El producto debe estar activo y clasificado.',
                    );
                    return;
                  }
                  for (final key in [
                    'mantenimiento',
                    'calibracion',
                    'revision',
                  ]) {
                    if (_fields[key]!.text.trim().isNotEmpty &&
                        DateTime.tryParse(_fields[key]!.text.trim()) == null) {
                      setState(
                        () => _qrError = 'Revisa las fechas del equipo.',
                      );
                      return;
                    }
                  }
                  Navigator.pop(context, {
                    'producto_id': _product,
                    'ubicacion_id': _shelf,
                    for (final f in _fields.entries)
                      f.key:
                          const [
                            'cantidad',
                            'factor',
                            'costo_unitario',
                            'peso_base',
                          ].contains(f.key)
                          ? num.tryParse(f.value.text)
                          : f.key == 'vencimiento' &&
                                ['equipo', 'consumible'].contains(product.tipo)
                          ? ''
                          : f.value.text.trim(),
                  });
                },
          child: const Text('Agregar al borrador'),
        ),
      ],
    );
  }
}

class _OutgoingDialog extends ConsumerStatefulWidget {
  final List<InventoryItem> products;
  final List<Shelf> shelves;
  final List<Map<String, dynamic>> stock;
  final bool transfer;
  final Map<String, dynamic>? seed;
  const _OutgoingDialog({
    required this.products,
    required this.shelves,
    required this.stock,
    required this.transfer,
    this.seed,
  });
  @override
  ConsumerState<_OutgoingDialog> createState() => _OutgoingDialogState();
}

class _OutgoingDialogState extends ConsumerState<_OutgoingDialog> {
  late String? _product = widget.seed?['producto_id'];
  late String? _origin = widget.seed?['ubicacion_id'];
  late String? _lotId = widget.seed?['lote_id'];
  String? _destination, _existence;
  Future<void> _scanOrigin() async {
    try {
      final selection = await readInventoryQr(context, ref);
      if (selection == null || !mounted) return;
      final record = Map<String, dynamic>.from(selection.data['registro']);
      if (selection.qr.type == InventoryQrType.lote &&
          (record['revision_pendiente'] == true || record['bloqueado'] == true))
        throw const FormatException(
          'El lote requiere revisión o está bloqueado.',
        );
      final seed = inventoryQrFields(selection.qr, record);
      setState(() {
        _qrError = null;
        if (seed['producto_id'] != null) {
          _product = seed['producto_id'];
          _lotId = seed['lote_id'];
        }
        if (seed['ubicacion_id'] != null) {
          _origin = seed['ubicacion_id'];
          _destination = null;
        }
        _existence = null;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          _existence = null;
          _qrError = 'No se pudo seleccionar el QR: $e';
        });
    }
  }

  String _type = 'consumo';
  String? _base;
  final _quantity = TextEditingController();
  final _reason = TextEditingController();
  final _exception = TextEditingController();
  final _transport = TextEditingController();
  final _packaging = TextEditingController();
  final _cold = TextEditingController();
  final _cost = TextEditingController(text: '0');
  @override
  void dispose() {
    for (final c in [
      _quantity,
      _reason,
      _exception,
      _transport,
      _packaging,
      _cold,
      _cost,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _qrError;
  String? _quantityError;
  Future<void> _scanDestination() async {
    try {
      final selection = await readInventoryQr(
        context,
        ref,
        expectedType: InventoryQrType.estanteria,
      );
      if (!mounted || selection == null) return;
      final qr = selection.qr;
      final valid = widget.shelves.any((s) => s.id == qr.id && s.isActive);
      setState(() {
        _qrError = !valid
            ? 'Ubicación no disponible'
            : qr.id == _origin
            ? 'El destino debe ser distinto del origen'
            : null;
        _destination = _qrError == null ? qr.id : null;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          _destination = null;
          _qrError = 'No se pudo seleccionar el destino: $e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.transfer ? 'Preparar traslado' : 'Registrar salida'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cantidades en unidad base. Selección automática FEFO/FIFO; el equipo requiere selección individual.',
            ),
            if ((ref.watch(inventoryQrTypesProvider).valueOrNull ?? {})
                .isNotEmpty)
              OutlinedButton.icon(
                onPressed: _scanOrigin,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear producto, lote u origen'),
              ),
            if (_lotId != null)
              const Text(
                'Selecciona la ubicación y una existencia del lote escaneado.',
              ),
            DropdownButtonFormField<String>(
              key: ValueKey('product-$_product'),
              initialValue: _product,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Producto'),
              items: [
                for (final p in widget.products)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text('${p.displayName} · ${p.unidadBase}'),
                  ),
              ],
              onChanged: (v) => setState(() {
                _product = v;
                _lotId = null;
                _existence = null;
                _qrError = null;
              }),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey('origin-$_origin'),
              initialValue: _origin,
              decoration: const InputDecoration(labelText: 'Origen'),
              items: [
                for (final s in widget.shelves.where((s) => s.isActive))
                  DropdownMenuItem(value: s.id, child: Text(s.codigo)),
              ],
              onChanged: (v) => setState(() {
                _origin = v;
                _destination = null;
                _existence = null;
                _qrError = null;
              }),
            ),
            if (widget.transfer)
              DropdownButtonFormField<String>(
                key: ValueKey(_destination),
                initialValue: _destination,
                decoration: const InputDecoration(labelText: 'Destino'),
                items: [
                  for (final s in widget.shelves.where(
                    (s) => s.isActive && s.id != _origin,
                  ))
                    DropdownMenuItem(value: s.id, child: Text(s.codigo)),
                ],
                onChanged: (v) => setState(() {
                  _destination = v;
                  _qrError = null;
                }),
              ),
            if (widget.transfer &&
                (ref.watch(inventoryQrTypesProvider).valueOrNull ?? {})
                    .contains(InventoryQrType.estanteria))
              OutlinedButton.icon(
                onPressed: _scanDestination,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear estantería destino'),
              ),
            if (_qrError != null)
              Text(_qrError!, style: AppTheme.styles(context).qrErrorText),
            if (_quantityError != null)
              Text(
                _quantityError!,
                style: AppTheme.styles(context).qrErrorText,
              ),
            DropdownButtonFormField<String>(
              key: ValueKey('$_product-$_origin-$_type-$_lotId'),
              initialValue: _existence,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Equipo o lote específico (opcional para granel)',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Automático FEFO / FIFO'),
                ),
                for (final s in widget.stock.where(
                  (s) =>
                      s['producto_id'] == _product &&
                      (_lotId == null || s['lote_id'] == _lotId) &&
                      s['ubicacion_id'] == _origin &&
                      ((!widget.transfer && ['baja', 'ajuste'].contains(_type))
                          ? (s['cantidad'] as num) > 0 &&
                                s['estado'] != 'transito'
                          : (s['disponible'] as num) > 0),
                ))
                  DropdownMenuItem(
                    value: s['id'] as String,
                    child: Text(
                      '${s['identificador'] ?? s['numero_lote'] ?? s['fecha_recepcion']} · ${s['disponible']}',
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _existence = v),
            ),
            if (!widget.transfer)
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Tipo de salida'),
                items: [
                  for (final t in ['venta', 'consumo', 'baja', 'ajuste'])
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => setState(() {
                  _type = v!;
                  _existence = null;
                }),
              ),
            for (final f in [
              (_quantity, 'Cantidad'),
              (_reason, 'Motivo'),
              (_exception, 'Motivo de excepción FEFO / FIFO'),
              if (widget.transfer) ...[
                (_transport, 'Transporte'),
                (_packaging, 'Embalaje'),
                (_cold, 'Refrigeración / conservación aplicable'),
                (_cost, 'Costo total de transporte'),
              ],
            ])
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: f.$1,
                  onChanged: (_) {
                    if (_quantityError != null)
                      setState(() => _quantityError = null);
                  },
                  decoration: InputDecoration(labelText: f.$2),
                ),
              ),
            if (widget.transfer)
              DropdownButtonFormField<String>(
                initialValue: _base,
                decoration: const InputDecoration(
                  labelText: 'Base del costo compartido',
                ),
                items: [
                  for (final b in ['peso', 'volumen', 'espacio'])
                    DropdownMenuItem(value: b, child: Text(b)),
                ],
                onChanged: (v) => _base = v,
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed:
            _product == null ||
                _origin == null ||
                _qrError != null ||
                (_lotId != null && _existence == null) ||
                (widget.transfer && _destination == null)
            ? null
            : () {
                final quantity = num.tryParse(_quantity.text);
                final selected = widget.stock
                    .where((s) => s['id'] == _existence)
                    .firstOrNull;
                if (quantity == null ||
                    quantity <= 0 ||
                    (selected != null &&
                        quantity >
                            (selected[!widget.transfer &&
                                        ['baja', 'ajuste'].contains(_type)
                                    ? 'cantidad'
                                    : 'disponible']
                                as num))) {
                  setState(
                    () => _quantityError =
                        'Introduce una cantidad positiva y disponible.',
                  );
                  return;
                }
                Navigator.pop(context, {
                  'producto_id': _product,
                  'origen_id': _origin,
                  'destino_id': _destination,
                  'existencia_id': _existence,
                  'cantidad': num.tryParse(_quantity.text),
                  'tipo': _type,
                  'motivo': _reason.text.trim(),
                  'motivo_fefo': _exception.text.trim(),
                  if (widget.transfer) ...{
                    'transporte': _transport.text.trim(),
                    'embalaje': _packaging.text.trim(),
                    'refrigeracion': _cold.text.trim(),
                    'costo': num.tryParse(_cost.text),
                    'base_costo': _base,
                  },
                });
              },
        child: Text(
          widget.transfer ? 'Guardar traslado en borrador' : 'Confirmar salida',
        ),
      ),
    ],
  );
}

class _OperationDateField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool includeTime;
  const _OperationDateField({
    required this.controller,
    required this.label,
    this.includeTime = false,
  });

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final date = DateTime.tryParse(value.text)?.toLocal();
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(
          date == null
              ? 'Seleccionar fecha'
              : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'
                    '${includeTime ? ' · ${TimeOfDay.fromDateTime(date).format(context)}' : ''}',
        ),
        trailing: const Icon(Icons.calendar_month),
        onTap: () async {
          final initial = date ?? DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: DateTime(initial.year < 2000 ? initial.year : 2000),
            lastDate: DateTime(
              initial.year > 2100 ? initial.year : 2100,
              12,
              31,
            ),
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
              picked.year,
              picked.month,
              picked.day,
              time.hour,
              time.minute,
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
