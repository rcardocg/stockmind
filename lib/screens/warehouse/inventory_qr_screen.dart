/// ═════════════════════════════════════════════
/// FILE: inventory_qr_screen.dart
/// PURPOSE: Generar y consultar etiquetas QR usando los datos reales de almacén
/// STATUS: READY
/// NEXT PHASE: Conectar traslados cuando se implemente autenticación
/// ═════════════════════════════════════════════
library;

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/inventory_qr.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../providers/lot_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/inventory_qr_dialog.dart';
import 'qr_scanner_screen.dart';
import 'inventory_flow_screen.dart';
import '../../repositories/organization_repository.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class InventoryQrScreen extends ConsumerStatefulWidget {
  const InventoryQrScreen({super.key, this.initialQr});
  final InventoryQr? initialQr;

  @override
  ConsumerState<InventoryQrScreen> createState() => _InventoryQrScreenState();
}

class _InventoryQrScreenState extends ConsumerState<InventoryQrScreen> {
  InventoryQrType _type = InventoryQrType.lote;
  @override
  void initState() {
    super.initState();
    if (widget.initialQr != null)
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _showRecord(widget.initialQr!, generate: true),
      );
  }

  String? _selectedId;
  bool _loading = false;
  String? _error;

  Future<void> _readQr() async {
    final qr = await Navigator.push<InventoryQr>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (qr != null && mounted) await _showRecord(qr);
  }

  Future<void> _showRecord(InventoryQr qr, {bool generate = false}) async {
    if (_loading) return;
    final original = OrganizationRepository.current;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(inventoryFlowRepositoryProvider)
          .resolveQr(qr, generate: generate);
      if (!mounted || OrganizationRepository.current != original) return;
      final record = Map<String, dynamic>.from(data['registro']);
      final positions = List<Map<String, dynamic>>.from(data['existencias']);
      final products = List<Map<String, dynamic>>.from(data['productos']);
      final shelves = List<Map<String, dynamic>>.from(data['estanterias']);
      String productName(String? id) =>
          products.where((p) => p['id'] == id).firstOrNull?['nombre']
              as String? ??
          products.where((p) => p['id'] == id).firstOrNull?['sku'] as String? ??
          'Producto no disponible';
      String location(Map<String, dynamic> s) => s['ubicacion_id'] == null
          ? (s['estado'] == 'transito' ? 'En tránsito' : 'Sin ubicación')
          : shelves
                        .where((x) => x['id'] == s['ubicacion_id'])
                        .firstOrNull?['codigo']
                    as String? ??
                'Ubicación no disponible';
      final title = switch (qr.type) {
        InventoryQrType.producto =>
          'Producto ${record['nombre'] ?? record['sku']}',
        InventoryQrType.lote => 'Lote ${record['numero_lote']}',
        InventoryQrType.estanteria => 'Estantería ${record['codigo']}',
        InventoryQrType.cama => 'Cama ${record['codigo'] ?? qr.id}',
      };
      final legacy =
          qr.type == InventoryQrType.lote &&
          record['revision_pendiente'] == true;
      final enabled = (data['qr_tipos'] as List).contains(qr.type.key);
      final consultationOnly = data['solo_consulta'] == true;
      final recordedLots = List<Map<String, dynamic>>.from(
        data['lotes'] as List? ?? [],
      );
      final description = <String>[
        if (qr.type == InventoryQrType.lote) productName(record['id_producto']),
        if (qr.type == InventoryQrType.lote)
          'Vencimiento: ${record['fecha_vencimiento'] ?? (consultationOnly ? 'No registrado' : 'No aplica')}',
        if (legacy) 'Pendiente de revisión histórica; no representa existencias operativas.',
        if (qr.type == InventoryQrType.lote && record['bloqueado'] == true)
          'Lote bloqueado',
        if (qr.type == InventoryQrType.estanteria && !consultationOnly) ...[
          'Capacidad: ${record['capacidad'] ?? 'Sin medir'}',
          'Condiciones: ${(record['condiciones'] as List? ?? []).join(', ')}',
        ],
        if (consultationOnly) 'Esta vista consulta etiquetas. Gestiona ingresos, salidas y traslados desde Almacén.',
        if (consultationOnly && recordedLots.isEmpty)
          'Sin lotes asociados visibles.',
        if (consultationOnly)
          for (final lot in recordedLots)
            '${productName(lot['id_producto'])} · Lote ${lot['numero_lote']}\n'
                'Vence: ${lot['fecha_vencimiento'] ?? 'No registrado'} · Ubicación registrada: '
                '${shelves.where((s) => s['id'] == lot['id_estanteria']).firstOrNull?['codigo'] ?? 'Sin ubicación registrada'}'
                '${lot.containsKey('cantidad') ? '\nCantidad: ${lot['cantidad'] ?? 'Por verificar'} · Proveedor: ${lot['proveedor'] ?? 'Por verificar'}\n${lot['especificaciones'] ?? ''}' : ''}',
        if (positions.isEmpty && !consultationOnly)
          'Sin existencias visibles para tus permisos.',
        for (final s in positions)
          '${productName(s['producto_id'])} · ${location(s)} · ${s['cantidad']} ${s['unidad_base']} · Disponible: ${s['disponible']} · ${s['estado']}\nLote: ${s['numero_lote'] ?? 'No aplica'} · Vence: ${s['vencimiento'] ?? 'No aplica'}',
        if (!enabled) 'Etiqueta histórica: este tipo ya no está habilitado para nuevas operaciones QR.',
      ].join('\n');
      setState(() => _loading = false);
      final operation = await showInventoryQrDialog(
        context,
        qr: qr,
        title: title,
        description: description,
        operations:
            !consultationOnly &&
                enabled &&
                !legacy &&
                record['bloqueado'] != true
            ? {
                'ingreso': 'Recibir productos',
                'retiro': 'Registrar salida',
                'traslado': 'Preparar traslado',
              }
            : const {},
      );
      if (operation != null &&
          mounted &&
          OrganizationRepository.current == original) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => InventoryFlowScreen(
              initialTab: operation == 'ingreso'
                  ? 0
                  : operation == 'retiro'
                  ? 1
                  : 2,
              initialQr: qr,
              initialOperation: operation,
            ),
          ),
        );
        ref.invalidate(lotsProvider);
        ref.invalidate(inventoryProvider);
        ref.invalidate(shelvesProvider);
      }
    } catch (error) {
      AppLogger.error('ERROR_INVENTORY_QR_LOOKUP', error);
      if (mounted)
        setState(() {
          _loading = false;
          _error = error is FormatException ? error.message : 'No se pudo consultar el QR. Verifica conexión, organización y permisos.';
        });
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Widget _selector(Map<String, String> records) {
    if (records.isEmpty) {
      if (ref.read(inventoryConsultationOnlyProvider)) {
        return Text(switch (_type) {
          InventoryQrType.producto =>
            'No hay productos registrados en esta empresa.',
          InventoryQrType.lote =>
            'No hay lotes asociados visibles en esta sucursal.',
          InventoryQrType.estanteria =>
            'No hay estanterías registradas en esta sucursal.',
          InventoryQrType.cama =>
            'No hay camas registradas en esta sucursal.',
        }, style: AppTheme.styles(context).supportingText);
      }
      return Text(
        _type == InventoryQrType.producto
            ? 'No hay productos registrados. Crea uno en Productos.'
            : _type == InventoryQrType.lote
            ? 'No hay lotes registrados. Valida una recepción para generar su etiqueta.'
            : 'No hay estanterías registradas. Crea una en Estanterías para generar su etiqueta.',
        style: AppTheme.styles(context).supportingText,
      );
    }
    final selected = records.containsKey(_selectedId) ? _selectedId : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('${_type.key}:$selected'),
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Seleccionar ${_type.label.toLowerCase()}',
          ),
          items: records.entries
              .map(
                (record) => DropdownMenuItem(
                  value: record.key,
                  child: Text(
                    record.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: _loading ? null : (id) => setState(() => _selectedId = id),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: selected == null || _loading
              ? null
              : () => _showRecord(
                  InventoryQr(type: _type, id: selected),
                  generate: true,
                ),
          icon: const Icon(Icons.qr_code),
          label: const Text('Generar etiqueta QR'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(inventoryProvider).valueOrNull ?? const [];
    final productNames = {
      for (final product in products) product.id: product.displayName,
    };
    final types = ref.watch(inventoryQrTypesProvider);
    final enabled = types.valueOrNull ?? <InventoryQrType>{};
    final currentType = enabled.contains(_type) ? _type : enabled.firstOrNull;
    if (currentType != null) _type = currentType;
    final records = _type == InventoryQrType.producto
        ? ref
              .watch(inventoryProvider)
              .whenData(
                (products) => {
                  for (final p in products.where((p) => p.isActive))
                    p.id: '${p.sku} · ${p.displayName}',
                },
              )
        : _type == InventoryQrType.lote
        ? ref
              .watch(lotsProvider)
              .whenData(
                (lots) => {
                  for (final lot in lots)
                    lot.id:
                        '${lot.numeroLote} · ${productNames[lot.idProducto] ?? lot.idProducto}',
                },
              )
        : ref
              .watch(shelvesProvider)
              .whenData(
                (shelves) => {
                  for (final shelf in shelves)
                    shelf.id:
                        '${shelf.codigo}${shelf.isActive ? '' : ' (inactiva)'}',
                },
              );

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: AppBar(title: const Text('Etiquetas QR')),
      body: SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTheme.contentMaxWidth,
          ),
          child: ListView(
              padding: AppTheme.pagePadding,
              children: [
                Text(
                  'Identifica tu inventario',
                  style: AppTheme.styles(context).sectionTitle,
                ),
                const SizedBox(height: 8),
                Text(
                  'Genera etiquetas para los tipos habilitados o consulta una etiqueta existente.',
                  style: AppTheme.styles(context).supportingText,
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _readQr,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Leer etiqueta QR'),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: AppTheme.sectionPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Generar etiqueta',
                          style: AppTheme.styles(context).sectionTitle,
                        ),
                        const SizedBox(height: 16),
                        if (types.isLoading) const LinearProgressIndicator(),
                        if (types.hasError)
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(inventoryQrTypesProvider),
                            child: const Text(
                              'No se pudo cargar la configuración QR. Reintentar',
                            ),
                          ),
                        if (!types.isLoading &&
                            !types.hasError &&
                            enabled.isEmpty)
                          const Text(
                            'Configura los tipos QR desde Mi organización para generar etiquetas.',
                          ),
                        if (enabled.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final type in enabled)
                                ChoiceChip(
                                  label: Text(type.label),
                                  selected: _type == type,
                                  onSelected: _loading
                                      ? null
                                      : (_) => setState(() {
                                          _type = type;
                                          _selectedId = null;
                                          _error = null;
                                        }),
                                ),
                            ],
                          ),
                        const SizedBox(height: 20),
                        if (enabled.isNotEmpty)
                          records.when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => Column(
                              children: [
                                Text(
                                  'No se pudieron cargar los registros.',
                                  style: AppTheme.styles(context)
                                      .supportingText,
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    if (_type == InventoryQrType.lote) {
                                      ref.invalidate(lotsProvider);
                                    } else {
                                      ref.invalidate(shelvesProvider);
                                    }
                                  },
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Reintentar'),
                                ),
                              ],
                            ),
                            data: _selector,
                          ),
                      ],
                    ),
                  ),
                ),
                if (_loading) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: AppTheme.styles(context).qrErrorText,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Cada etiqueta conserva el mismo identificador. Escanear consulta datos; cada operación requiere validación y confirmación.',
                  style: AppTheme.styles(context).supportingText,
                ),
              ],
            ),
          ),
        ),
    );
  }
}
