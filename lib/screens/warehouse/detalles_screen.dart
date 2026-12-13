library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/shelf_compartment_model.dart';
import '../../models/shelf_model.dart';
import '../../navigation/route_names.dart';
import 'shelf_detail_screen.dart';
import 'shelves_screen.dart';
import '../../providers/app_providers.dart';
import '../../providers/shelf_compartment_provider.dart';
import '../../providers/shelf_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/warehouse_bento.dart';

// ─── Modelo de datos ──────────────────────────────────────────────────────────

class ShelfWeightSummary {
  const ShelfWeightSummary({
    required this.shelfId,
    required this.shelfCode,
    required this.readings,
    this.productName,
    this.productUnit,
    this.stockDisponible,
    this.pesoUnidadG,
    this.minimoUnidades,
    this.tempMinC,
    this.tempMaxC,
  });

  final String shelfId;
  final String shelfCode;
  final List<WeightReading> readings;
  final String? productName;
  final String? productUnit;
  final num? stockDisponible;

  /// Peso de una unidad según estante_compartimentos (null si no configurado).
  final double? pesoUnidadG;

  /// Mínimo de unidades antes de alerta.
  final int? minimoUnidades;

  /// Temperatura mínima configurada en °C (null = sin límite).
  final double? tempMinC;

  /// Temperatura máxima configurada en °C (null = sin límite).
  final double? tempMaxC;

  WeightReading? get latest =>
      readings.isEmpty ? null : readings.reduce((a, b) => a.ts.isAfter(b.ts) ? a : b);

  num get latestWeight => latest?.pesoGramos ?? 0;
  bool get hasWeight => latestWeight > 0;
  bool get hasReadings => readings.isNotEmpty;

  /// Unidades calculadas: peso actual / peso por unidad. Null si no configurado.
  double? get unidadesActuales {
    if (pesoUnidadG == null || pesoUnidadG! <= 0) return null;
    return latestWeight.toDouble() / pesoUnidadG!;
  }

  /// True si las unidades están por debajo del mínimo configurado.
  bool get bajoMinimo {
    final u = unidadesActuales;
    if (u == null || minimoUnidades == null) return false;
    return u < minimoUnidades!;
  }
}

class WeightReading {
  const WeightReading({
    required this.id,
    required this.pesoGramos,
    required this.ts,
  });
  final String id;
  final num pesoGramos;
  final DateTime ts;
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final shelfWeightProvider =
    FutureProvider.autoDispose<List<ShelfWeightSummary>>((ref) async {
  final supabase = Supabase.instance.client;

  String? empresaId;
  final ctx = ref.watch(organizationContextProvider);
  if (ctx != null) {
    empresaId = ctx.empresaId;
  } else {
    empresaId = OrganizationRepository.current?.empresaId;
  }
  if (empresaId == null) return [];

  // 1. Estanterías activas de la empresa
  final shelves = await supabase
      .from('estanterias')
      .select('id, codigo')
      .eq('empresa_id', empresaId)
      .eq('is_active', true);

  if (shelves.isEmpty) return [];

  final shelfIds = shelves.map((s) => s['id'] as String).toList();

  // 2. Lecturas de peso de esas estanterías
  final readings = await supabase
      .from('lecturas_peso')
      .select('id, estanteria_id, inventario_id, peso_gramos, creado_en')
      .inFilter('estanteria_id', shelfIds)
      .order('creado_en', ascending: false)
      .limit(200);

  // 3. IDs de productos referenciados en las lecturas
  final productIds = readings
      .map((r) => r['inventario_id'] as String?)
      .whereType<String>()
      .toSet()
      .toList();

  Map<String, Map<String, dynamic>> products = {};
  if (productIds.isNotEmpty) {
    final rows = await supabase
        .from('inventario')
        .select('id, nombre, unidad_base')
        .inFilter('id', productIds);
    for (final row in rows) {
      products[row['id'] as String] = row;
    }
  }

  // 4. Buscar en lotes el producto y stock de cada estantería (también para las que ya
  //    tienen inventario_id en las lecturas, para mostrar el stock disponible actual).
  final lots = await supabase
      .from('lotes')
      .select('id, id_estanteria, id_producto, cantidad, numero_lote, fecha_vencimiento')
      .inFilter('id_estanteria', shelfIds)
      .gt('cantidad', 0)
      .order('fecha_vencimiento', ascending: true);

  // Acumular stock y detectar producto por estantería
  final Map<String, String> shelfToProduct = {};
  final Map<String, num> shelfStock = {};
  for (final lot in lots) {
    final sid = lot['id_estanteria'] as String?;
    if (sid == null) continue;
    final prodId = lot['id_producto'] as String? ?? '';
    if (!shelfToProduct.containsKey(sid)) shelfToProduct[sid] = prodId;
    shelfStock[sid] = (shelfStock[sid] ?? 0) + ((lot['cantidad'] as num?) ?? 0);
  }

  // Cargar nombres de productos no resueltos aún
  final missingIds = shelfToProduct.values
      .where((id) => id.isNotEmpty && !products.containsKey(id))
      .toSet()
      .toList();
  if (missingIds.isNotEmpty) {
    final rows = await supabase
        .from('inventario')
        .select('id, nombre, unidad_base')
        .inFilter('id', missingIds);
    for (final row in rows) {
      products[row['id'] as String] = row;
    }
  }

  // 5. Cargar configuración de compartimentos para calcular unidades
  //    Mapeamos (estanteria_id, inventario_id) → {pesoUnidadG, minimoUnidades}
  final compartRows = await supabase
      .from('estante_compartimentos')
      .select('estanteria_id, inventario_id, peso_unidad_g, minimo_unidades, temp_min_c, temp_max_c')
      .inFilter('estanteria_id', shelfIds);

  // Mapa: estanteria_id → primer compartimento con inventario_id coincidente
  // Si no hay inventario_id en el compartimento, tomamos el primero disponible
  final Map<String, Map<String, dynamic>> shelfCompartConfig = {};
  for (final row in compartRows) {
    final sid = row['estanteria_id'] as String?;
    if (sid == null) continue;
    // Preferir el compartimento cuyo inventario_id coincida con el de la última lectura
    if (!shelfCompartConfig.containsKey(sid)) {
      shelfCompartConfig[sid] = row;
    }
  }

  // 6. Construir summaries por estantería
  return shelves.map((shelf) {
    final sid = shelf['id'] as String;
    final shelfReadings = readings
        .where((r) => r['estanteria_id'] == sid)
        .map((r) => WeightReading(
              id: r['id'] as String,
              pesoGramos: (r['peso_gramos'] as num?) ?? 0,
              ts: DateTime.tryParse('${r['creado_en']}') ?? DateTime(0),
            ))
        .toList();

    final lastWithProduct = readings
        .where((r) => r['estanteria_id'] == sid && r['inventario_id'] != null)
        .firstOrNull;
    final productId = lastWithProduct?['inventario_id'] as String? ??
        shelfToProduct[sid];
    final product = productId != null ? products[productId] : null;

    // Buscar compartimento más relevante: preferir el que coincide con inventario_id de la lectura
    Map<String, dynamic>? compartConfig;
    if (productId != null) {
      compartConfig = compartRows.where((r) =>
          r['estanteria_id'] == sid && r['inventario_id'] == productId).firstOrNull;
    }
    compartConfig ??= shelfCompartConfig[sid];

    return ShelfWeightSummary(
      shelfId: sid,
      shelfCode: shelf['codigo'] as String? ?? sid.substring(0, 8),
      readings: shelfReadings,
      productName: product?['nombre'] as String?,
      productUnit: product?['unidad_base'] as String?,
      stockDisponible: shelfStock[sid],
      pesoUnidadG: (compartConfig?['peso_unidad_g'] as num?)?.toDouble(),
      minimoUnidades: compartConfig?['minimo_unidades'] as int?,
      tempMinC: (compartConfig?['temp_min_c'] as num?)?.toDouble(),
      tempMaxC: (compartConfig?['temp_max_c'] as num?)?.toDouble(),
    );
  }).toList()
    ..sort((a, b) {
      if (a.hasWeight != b.hasWeight) return a.hasWeight ? -1 : 1;
      final ta = a.latest?.ts ?? DateTime(0);
      final tb = b.latest?.ts ?? DateTime(0);
      return tb.compareTo(ta);
    });
});

// ─── Provider: sensores sin empresa ──────────────────────────────────────────

final availableSensorsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final empresaId = ref.watch(organizationContextProvider)?.empresaId ??
      OrganizationRepository.current?.empresaId;
  if (empresaId == null) return [];
  final rows = await Supabase.instance.client.rpc(
    'buscar_sensores_disponibles',
    params: {'p_empresa_id': empresaId},
  );
  return List<Map<String, dynamic>>.from(rows as List);
});

// ─── Helpers ──────────────────────────────────────────────────────────────────

String _timeAgo(DateTime ts) {
  final diff = DateTime.now().toUtc().difference(ts.toUtc());
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'hace ${diff.inHours} h';
  return 'hace ${diff.inDays} d';
}

// ─── Pantalla ─────────────────────────────────────────────────────────────────

class DetallesScreen extends ConsumerStatefulWidget {
  const DetallesScreen({super.key});

  @override
  ConsumerState<DetallesScreen> createState() => _DetallesScreenState();
}

class _DetallesScreenState extends ConsumerState<DetallesScreen> {
  Future<void> _refresh() async {
    ref.invalidate(shelfWeightProvider);
    ref.invalidate(availableSensorsProvider);
    await Future.wait([
      ref.read(shelfWeightProvider.future),
      ref.read(availableSensorsProvider.future),
    ]);
  }

  Future<void> _createSensor() async {
    final ctx = OrganizationRepository.current;
    if (ctx == null) return;
    final codeCtrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dlg) => AlertDialog(
        title: const Text('Nuevo sensor'),
        content: TextField(
          controller: codeCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Código del sensor',
            hintText: 'ej. EST-A-01, ESTANTE-FRIO',
          ),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(dlg, v.trim());
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlg),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final v = codeCtrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(dlg, v);
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    codeCtrl.dispose();
    if (code == null || !mounted) return;
    try {
      final repo = ref.read(shelfRepositoryProvider);
      final newShelf = await repo.addShelf(
        Shelf(id: 'placeholder', codigo: code),
      );
      ref.invalidate(shelvesProvider);
      ref.invalidate(shelfWeightProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dlg) => AlertDialog(
          title: Text('Sensor "${newShelf.codigo}" registrado'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Copia este ID para configurar el dispositivo IoT:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        newShelf.id,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      tooltip: 'Copiar UUID',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: newShelf.id),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('UUID copiado')),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dlg),
              child: const Text('Listo'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al registrar sensor: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctx = ref.watch(organizationContextProvider) ?? OrganizationRepository.current;
    final isAdmin = ctx?.administrador == true;
    final consultaOnly = ctx?.consultaOnly == true;
    final shelvesAsync = ref.watch(shelfWeightProvider);
    final availableAsync = ref.watch(availableSensorsProvider);

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: const CustomAppBar(
        title: 'Sensores IoT',
        role: UserRole.WAREHOUSE,
      ),
      floatingActionButton: isAdmin && !consultaOnly
          ? FloatingActionButton.extended(
              onPressed: _createSensor,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nuevo sensor'),
            )
          : null,
      body: ClinicalContent(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: shelvesAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) => _SensoresError(
              message: '$e',
              onRetry: () => ref.invalidate(shelfWeightProvider),
            ),
            data: (summaries) => _SensoresContent(
              summaries: summaries,
              availableAsync: availableAsync,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Contenido principal ──────────────────────────────────────────────────────

class _SensoresContent extends ConsumerStatefulWidget {
  const _SensoresContent({
    required this.summaries,
    required this.availableAsync,
  });

  final List<ShelfWeightSummary> summaries;
  final AsyncValue<List<Map<String, dynamic>>> availableAsync;

  @override
  ConsumerState<_SensoresContent> createState() => _SensoresContentState();
}

class _SensoresContentState extends ConsumerState<_SensoresContent> {
  bool _busy = false;

  Future<void> _editCompartment(ShelfWeightSummary s) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _CompartmentQuickDialog(
        shelf: Shelf(id: s.shelfId, codigo: s.shelfCode),
      ),
    );
    ref.invalidate(shelfWeightProvider);
  }

  Future<void> _addReading(ShelfWeightSummary s) async {
    final ctrl = TextEditingController();
    final grams = await showDialog<num>(
      context: context,
      builder: (dlg) => AlertDialog(
        title: Text('Peso manual · ${s.shelfCode}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Peso en gramos',
            suffixText: 'g',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) {
            final n = num.tryParse(v);
            if (n != null) Navigator.pop(dlg, n);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlg),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final n = num.tryParse(ctrl.text);
              if (n != null) Navigator.pop(dlg, n);
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (grams == null || !mounted) return;
    try {
      await Supabase.instance.client.from('lecturas_peso').insert({
        'estanteria_id': s.shelfId,
        'peso_gramos': grams,
      });
      ref.invalidate(shelfWeightProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${grams}g registrado en ${s.shelfCode}.')),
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

  Future<void> _claim(Map<String, dynamic> sensor) async {
    final ctx = OrganizationRepository.current;
    if (ctx == null || !ctx.administrador) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlg) => AlertDialog(
        title: Text('Vincular "${sensor['codigo']}"'),
        content: Text(
          '${sensor['total_lecturas']} lectura'
          '${(sensor['total_lecturas'] as num) == 1 ? '' : 's'} registrada'
          '${(sensor['total_lecturas'] as num) == 1 ? '' : 's'}.\n\n'
          '¿Asignar a tu empresa y sucursal actuales?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlg, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dlg, true),
            child: const Text('Vincular'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('vincular_sensor', params: {
        'p_estanteria_id': sensor['estanteria_id'],
        'p_empresa_id': ctx.empresaId,
        'p_sucursal_id': ctx.sucursalId,
      });
      ref.invalidate(availableSensorsProvider);
      ref.invalidate(shelfWeightProvider);
      ref.invalidate(shelvesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sensor "${sensor['codigo']}" vinculado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo vincular: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summaries = widget.summaries;
    final available = widget.availableAsync.valueOrNull ?? [];
    final orgCtx = ref.watch(organizationContextProvider)
        ?? OrganizationRepository.current;
    final isAdmin = orgCtx?.administrador == true;
    final consultaOnly = orgCtx?.consultaOnly == true;

    final active = summaries.where((s) => s.hasWeight).toList();
    final inactive =
        summaries.where((s) => s.hasReadings && !s.hasWeight).toList();
    final noReadings = summaries.where((s) => !s.hasReadings).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppTheme.pagePadding,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sensores IoT',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppTheme.spaceXS),
            Text(
              'Inventario inteligente por peso · estanterías monitoreadas',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceLG),

        // Métricas rápidas
        AdaptiveClinicalPanels(
          minPanelWidth: 130,
          maxColumns: 4,
          children: [
            WarehouseMetricCard(
              label: 'Activos',
              icon: Icons.sensors,
              value: active.length,
              detail: 'Con peso registrado',
            ),
            WarehouseMetricCard(
              label: 'Vacíos',
              icon: Icons.sensors_off_outlined,
              value: inactive.length,
              detail: 'Último peso = 0 g',
            ),
            WarehouseMetricCard(
              label: 'Sin lecturas',
              icon: Icons.cloud_off_outlined,
              value: noReadings.length,
              detail: 'Registrados sin datos',
            ),
            if (isAdmin)
              WarehouseMetricCard(
                label: 'Sin vincular',
                icon: Icons.link_off_rounded,
                value: available.length,
                detail: 'Detectados sin empresa',
                warning: available.isNotEmpty,
              ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceLG),

        // Sensores sin vincular (solo admin)
        if (isAdmin && !consultaOnly && available.isNotEmpty) ...[
          WarehouseBentoCard(
            title: 'Sin vincular',
            subtitle:
                '${available.length} sensor${available.length == 1 ? '' : 'es'} '
                'con lecturas sin empresa asignada',
            accent: true,
            child: Column(
              children: [
                for (final s in available)
                  _SensorTile.unlinked(
                    sensor: s,
                    onClaim: _busy ? null : () => _claim(s),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.spaceLG),
        ],

        // Sin datos en absoluto
        if (summaries.isEmpty && available.isEmpty)
          WarehouseBentoCard(
            title: 'Sin sensores',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.sensors_off_outlined,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppTheme.spaceMD),
                  const Text(
                    'No hay sensores vinculados a esta empresa.\n\n'
                    '• Vincula un sensor usando la sección "Sin vincular"\n'
                    '• O registra uno nuevo con el botón flotante',
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (active.isNotEmpty) ...[
            WarehouseBentoCard(
              title: 'Activos',
              subtitle: 'Reportando peso actualmente',
              child: Column(
                children: [
                  for (final s in active)
                    _SensorTile.linked(
                      summary: s,
                      canEdit: true,
                      onAddReading: () => _addReading(s),
                      onEditCompartment: () => _editCompartment(s),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceLG),
          ],
          if (inactive.isNotEmpty) ...[
            WarehouseBentoCard(
              title: 'Vacíos',
              subtitle: 'Última lectura registrada fue 0 g',
              child: Column(
                children: [
                  for (final s in inactive)
                    _SensorTile.linked(
                      summary: s,
                      canEdit: true,
                      onAddReading: () => _addReading(s),
                      onEditCompartment: () => _editCompartment(s),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceLG),
          ],
          if (noReadings.isNotEmpty)
            WarehouseBentoCard(
              title: 'Sin lecturas',
              subtitle: 'Registrados pero el sensor no ha enviado datos aún',
              child: Column(
                children: [
                  for (final s in noReadings)
                    _SensorTile.linked(
                      summary: s,
                      canEdit: true,
                      onAddReading: () => _addReading(s),
                      onEditCompartment: () => _editCompartment(s),
                    ),
                ],
              ),
            ),
        ],

        const SizedBox(height: AppTheme.spaceLG),
        WarehouseBentoCard(
          title: 'Ir a',
          accent: true,
          child: Wrap(
            spacing: AppTheme.spaceMD,
            runSpacing: AppTheme.spaceSM,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ShelvesScreen(),
                    settings: const RouteSettings(name: RouteNames.SHELVES),
                  ),
                ),
                icon: const Icon(Icons.warehouse_outlined),
                label: const Text('Gestionar estanterías'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, RouteNames.INVENTORY_LIST),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Catálogo de productos'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }
}

// ─── Tile unificado de sensor ─────────────────────────────────────────────────

class _SensorTile extends StatelessWidget {
  const _SensorTile.linked({
    required ShelfWeightSummary summary,
    bool canEdit = false,
    VoidCallback? onAddReading,
    VoidCallback? onEditCompartment,
  })  : _summary = summary,
        _canEdit = canEdit,
        _onAddReading = onAddReading,
        _onEditCompartment = onEditCompartment,
        _sensor = null,
        _onClaim = null;

  const _SensorTile.unlinked({
    required Map<String, dynamic> sensor,
    VoidCallback? onClaim,
  })  : _sensor = sensor,
        _onClaim = onClaim,
        _summary = null,
        _canEdit = false,
        _onAddReading = null,
        _onEditCompartment = null;

  final ShelfWeightSummary? _summary;
  final Map<String, dynamic>? _sensor;
  final VoidCallback? _onClaim;
  final VoidCallback? _onAddReading;
  final VoidCallback? _onEditCompartment;
  final bool _canEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_summary != null) {
      final s = _summary;
      final isActive = s.hasWeight;
      final color = isActive ? scheme.primary : scheme.onSurfaceVariant;
      final timeAgo = s.latest == null ? '—' : _timeAgo(s.latest!.ts);

      return ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            isActive ? Icons.sensors : Icons.sensors_off_outlined,
            size: 22,
            color: color,
          ),
        ),
        title: Row(
          children: [
            Text(
              s.shelfCode,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            if (s.productName != null)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    s.productName!,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          [
            if (s.hasReadings)
              '${s.latestWeight} g · ${s.readings.length} lectura${s.readings.length == 1 ? '' : 's'} · $timeAgo'
            else
              'Sin lecturas',
            if (s.unidadesActuales != null)
              '${s.unidadesActuales!.toStringAsFixed(1)} unid.',
            if (s.stockDisponible != null)
              'Stock: ${s.stockDisponible} ${s.productUnit ?? ''}'.trim(),
            if (s.tempMinC != null || s.tempMaxC != null)
              '${s.tempMinC?.toStringAsFixed(1) ?? '—'}°C – ${s.tempMaxC?.toStringAsFixed(1) ?? '—'}°C',
          ].join(' · '),
          style:
              TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (s.bajoMinimo)
              Tooltip(
                message: 'Bajo mínimo (${s.minimoUnidades} unid. requeridas)',
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: scheme.error,
                ),
              ),
            if (s.readings.length > 1)
              _MiniSparkline(readings: s.readings.take(10).toList()),
            if (_canEdit) ...[
              IconButton(
                tooltip: 'Registrar peso manual',
                icon: const Icon(Icons.scale_outlined, size: 20),
                visualDensity: VisualDensity.compact,
                onPressed: _onAddReading,
              ),
              IconButton(
                tooltip: 'Editar compartimento',
                icon: const Icon(Icons.tune_rounded, size: 20),
                visualDensity: VisualDensity.compact,
                onPressed: _onEditCompartment,
              ),
            ],
          ],
        ),
      );
    }

    // Sensor sin vincular
    final s = _sensor!;
    final weight = s['ultimo_peso'] as num? ?? 0;
    final totalReadings = s['total_lecturas'] as num? ?? 0;
    final lastTs = DateTime.tryParse('${s['ultima_lectura'] ?? ''}');
    final timeAgo = lastTs == null ? '—' : _timeAgo(lastTs);

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          Icons.link_off_rounded,
          size: 22,
          color: scheme.primary,
        ),
      ),
      title: Text(
        s['codigo'] as String? ?? '—',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$weight g · '
            '$totalReadings lectura'
            '${totalReadings == 1 ? '' : 's'} · '
            '$timeAgo',
        style:
            TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
      trailing: FilledButton.icon(
        onPressed: _onClaim,
        icon: const Icon(Icons.link_rounded, size: 16),
        label: const Text('Vincular'),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

// ─── Sparkline mínimo ─────────────────────────────────────────────────────────

// ─── Modal de edición rápida de compartimento ────────────────────────────────

class _CompartmentQuickDialog extends ConsumerStatefulWidget {
  const _CompartmentQuickDialog({required this.shelf});
  final Shelf shelf;

  @override
  ConsumerState<_CompartmentQuickDialog> createState() =>
      _CompartmentQuickDialogState();
}

class _CompartmentQuickDialogState
    extends ConsumerState<_CompartmentQuickDialog> {
  int _extraSlots = 0;

  @override
  Widget build(BuildContext context) {
    final compartmentsAsync =
        ref.watch(shelfCompartmentsProvider(widget.shelf.id));

    return AlertDialog(
      title: Text('Compartimentos · ${widget.shelf.codigo}'),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 480,
        child: compartmentsAsync.when(
          loading: () =>
              const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Error: $e'),
          ),
          data: (compartments) {
            final nums = compartments.map((c) => c.compartimento).toSet();
            final maxExisting = nums.isEmpty ? 0 : nums.reduce((a, b) => a > b ? a : b);
            final total = maxExisting + _extraSlots;
            final slots = total == 0 ? 1 : total;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 1; i <= slots; i++) ...[
                    _CompartmentSection(
                      shelf: widget.shelf,
                      numero: i,
                      existing: compartments
                          .where((c) => c.compartimento == i)
                          .firstOrNull,
                    ),
                    if (i < slots) const Divider(height: 24),
                  ],
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => setState(() => _extraSlots++),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar compartimento'),
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

// ─── Sección de un compartimento dentro del modal ─────────────────────────────

class _CompartmentSection extends ConsumerStatefulWidget {
  const _CompartmentSection({
    required this.shelf,
    required this.numero,
    this.existing,
  });
  final Shelf shelf;
  final int numero;
  final ShelfCompartment? existing;

  @override
  ConsumerState<_CompartmentSection> createState() =>
      _CompartmentSectionState();
}

class _CompartmentSectionState extends ConsumerState<_CompartmentSection> {
  late final TextEditingController _productoCtrl;
  late final TextEditingController _pesoCtrl;
  late final TextEditingController _minimoCtrl;
  late final TextEditingController _tempMinCtrl;
  late final TextEditingController _tempMaxCtrl;
  String? _inventarioId;
  String? _inventarioNombre;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _productoCtrl = TextEditingController(text: e?.producto ?? '');
    _pesoCtrl = TextEditingController(
      text: e != null && e.pesoUnidadG > 0 ? e.pesoUnidadG.toString() : '',
    );
    _minimoCtrl = TextEditingController(
      text: e?.minimoUnidades.toString() ?? '1',
    );
    _tempMinCtrl = TextEditingController(
      text: e?.tempMinC?.toString() ?? '',
    );
    _tempMaxCtrl = TextEditingController(
      text: e?.tempMaxC?.toString() ?? '',
    );
    _inventarioId = e?.inventarioId;
  }

  @override
  void dispose() {
    _productoCtrl.dispose();
    _pesoCtrl.dispose();
    _minimoCtrl.dispose();
    _tempMinCtrl.dispose();
    _tempMaxCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickInventario() async {
    final rows = await Supabase.instance.client
        .from('inventario')
        .select('id, nombre, sku')
        .eq('is_active', true)
        .order('nombre');
    if (!mounted) return;
    final items = List<Map<String, dynamic>>.from(rows as List);
    final picked = await _showInventarioPicker(context, items);
    if (picked == null || !mounted) return;
    setState(() {
      _inventarioId = picked['id'] as String;
      _inventarioNombre = (picked['nombre'] as String?)?.isNotEmpty == true
          ? picked['nombre'] as String
          : picked['sku'] as String;
      if (_productoCtrl.text.isEmpty) {
        _productoCtrl.text = _inventarioNombre ?? '';
      }
    });
  }

  Future<void> _save() async {
    final producto = _productoCtrl.text.trim();
    if (producto.isEmpty) {
      setState(() => _error = 'El nombre del producto es obligatorio.');
      return;
    }
    final peso = double.tryParse(_pesoCtrl.text.trim()) ?? 0;
    if (peso <= 0) {
      setState(() => _error = 'El peso por unidad debe ser mayor a 0.');
      return;
    }
    final minimo = int.tryParse(_minimoCtrl.text.trim()) ?? 0;
    final tempMin = _tempMinCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(_tempMinCtrl.text.trim());
    final tempMax = _tempMaxCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(_tempMaxCtrl.text.trim());
    if ((_tempMinCtrl.text.trim().isNotEmpty && tempMin == null) ||
        (_tempMaxCtrl.text.trim().isNotEmpty && tempMax == null)) {
      setState(() => _error = 'Ingresa valores numéricos válidos para temperatura.');
      return;
    }
    if (tempMin != null && tempMax != null && tempMin >= tempMax) {
      setState(() => _error = 'Temp. mínima debe ser menor que la máxima.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final compartment = ShelfCompartment(
        id: widget.existing?.id ?? '',
        estanteriaId: widget.shelf.id,
        compartimento: widget.numero,
        producto: producto,
        inventarioId: _inventarioId,
        pesoUnidadG: peso,
        minimoUnidades: minimo,
        tempMinC: tempMin,
        tempMaxC: tempMax,
      );
      await ref
          .read(shelfCompartmentsProvider(widget.shelf.id).notifier)
          .upsert(compartment);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Compartimento ${widget.numero} guardado.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Error al guardar: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final hasData = widget.existing != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor:
                  hasData ? colors.primarySoft : colors.borderSubtle,
              foregroundColor:
                  hasData ? colors.primary : colors.textMuted,
              child: Text(
                '${widget.numero}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Compartimento ${widget.numero}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            if (hasData) ...[
              const Spacer(),
              Icon(Icons.check_circle_outline, size: 16, color: colors.success),
            ],
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _productoCtrl,
          decoration: const InputDecoration(
            labelText: 'Producto',
            hintText: 'ej. Alcohol, Gasas',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickInventario,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Producto en inventario (opcional)',
              isDense: true,
              border: OutlineInputBorder(),
              suffixIcon: Icon(Icons.search_rounded, size: 18),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: Text(
              _inventarioNombre ??
                  (widget.existing?.inventarioId != null
                      ? widget.existing!.inventarioId!.substring(0, 8)
                      : 'Sin vincular'),
              style: TextStyle(
                color: _inventarioId != null ? colors.textPrimary : colors.textMuted,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _pesoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Peso/unidad (g)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _minimoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Mínimo unidades',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _tempMinCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Temp. mín (°C)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _tempMaxCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Temp. máx (°C)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(_error!, style: TextStyle(fontSize: 12, color: colors.error)),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text('Guardar compartimento ${widget.numero}'),
          ),
        ),
      ],
    );
  }
}

// ─── Picker de inventario (inline) ────────────────────────────────────────────

Future<Map<String, dynamic>?> _showInventarioPicker(
  BuildContext context,
  List<Map<String, dynamic>> items,
) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => _InventarioPickerDialog(items: items),
  );
}

class _InventarioPickerDialog extends StatefulWidget {
  const _InventarioPickerDialog({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  State<_InventarioPickerDialog> createState() =>
      _InventarioPickerDialogState();
}

class _InventarioPickerDialogState extends State<_InventarioPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((item) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase();
      final sku = (item['sku'] as String? ?? '').toLowerCase();
      return nombre.contains(_query) || sku.contains(_query);
    }).toList();

    return AlertDialog(
      title: const Text('Seleccionar producto'),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Buscar...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final item = filtered[i];
                  final nombre = item['nombre'] as String?;
                  final sku = item['sku'] as String? ?? '';
                  return ListTile(
                    dense: true,
                    title: Text(nombre?.isNotEmpty == true ? nombre! : sku),
                    subtitle: nombre?.isNotEmpty == true ? Text(sku) : null,
                    onTap: () => Navigator.pop(ctx, item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

// ─── Sparkline mínimo ─────────────────────────────────────────────────────────

class _MiniSparkline extends StatelessWidget {
  const _MiniSparkline({required this.readings});
  final List<WeightReading> readings;

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty) return const SizedBox.shrink();
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 60,
      height: 28,
      child: CustomPaint(
        painter: _SparklinePainter(
          values:
              readings.reversed.map((r) => r.pesoGramos.toDouble()).toList(),
          color: color,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color});
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxV = values.reduce((a, b) => a > b ? a : b);
    if (maxV == 0) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final step = size.width / (values.length - 1);
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i * step;
      final y = size.height - (values[i] / maxV) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => old.values != values;
}

// ─── Error ────────────────────────────────────────────────────────────────────

class _SensoresError extends StatelessWidget {
  const _SensoresError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}
