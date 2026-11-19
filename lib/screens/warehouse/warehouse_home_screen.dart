/// Warehouse landing dashboard. Existing routes retain all editing workflows.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../repositories/simple_warehouse_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/warehouse_bento.dart';

typedef _Rows = List<Map<String, dynamic>>;

class WarehouseHomeScreen extends ConsumerWidget {
  const WarehouseHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simple = ref.watch(inventoryConsultationOnlyProvider);
    final snapshot = simple ? ref.watch(simpleWarehouseProvider) : null;
    final activity = simple
        ? snapshot!.whenData((data) => _rows(data, 'movimientos'))
        : ref.watch(inventoryFlowRowsProvider('movimientos_inventario'));
    final products = snapshot?.whenData((data) => _rows(data, 'productos'));
    final lots = snapshot?.whenData((data) => _rows(data, 'lotes'));
    final today = DateUtils.dateOnly(DateTime.now());
    final upcoming = lots?.whenData((rows) {
      final result = rows.where((lot) {
        final date = _expiry(lot);
        return date != null &&
            !date.isBefore(today) &&
            !date.isAfter(today.add(const Duration(days: 30)));
      }).toList();
      result.sort((a, b) => _expiry(a)!.compareTo(_expiry(b)!));
      return result;
    });

    Future<void> refresh() async {
      if (simple) {
        ref.invalidate(simpleWarehouseProvider);
        await ref.read(simpleWarehouseProvider.future);
      } else {
        ref.invalidate(inventoryFlowRowsProvider('movimientos_inventario'));
        await ref.read(
          inventoryFlowRowsProvider('movimientos_inventario').future,
        );
      }
    }

    void retry() {
      if (simple) {
        ref.invalidate(simpleWarehouseProvider);
      } else {
        ref.invalidate(inventoryFlowRowsProvider('movimientos_inventario'));
      }
    }

    final metrics = [
      _metric(
        'Productos registrados',
        Icons.inventory_2_outlined,
        products,
        simple
            ? 'Catálogo de la empresa'
            : 'Resumen por sucursal no disponible',
      ),
      _metric(
        'Lotes registrados',
        Icons.layers_outlined,
        lots,
        simple
            ? 'Registros de la sucursal'
            : 'Resumen por sucursal no disponible',
      ),
      _metric(
        'Próximos vencimientos',
        Icons.event_outlined,
        upcoming,
        simple
            ? 'De hoy a 30 días · lotes con fecha'
            : 'Consulta los lotes en Recepciones',
        warning: true,
      ),
      _metric(
        'Movimientos del período',
        Icons.swap_horiz_rounded,
        activity.whenData(
          (rows) => rows.where((row) {
            final date = DateTime.tryParse(
              '${simple ? row['fecha_operacion'] : row['solicitado_en']}',
            )?.toLocal();
            return date != null &&
                !date.isBefore(today.subtract(const Duration(days: 29))) &&
                date.isBefore(today.add(const Duration(days: 1)));
          }).toList(),
        ),
        simple ? 'Últimos 30 días · sucursal' : 'Últimos 30 días · empresa',
      ),
    ];
    final activityCard = WarehouseBentoCard(
      title: 'Actividad reciente',
      subtitle: simple
          ? 'Operaciones por fecha, incluidas las pendientes'
          : 'Últimos movimientos disponibles de la empresa',
      action: TextButton(
        onPressed: () => _open(context, RouteNames.WAREHOUSE_HISTORY),
        child: const Text('Ver historial'),
      ),
      child: activity.when(
        skipLoadingOnRefresh: false,
        loading: () => const _DashboardState(
          loading: true,
          message: 'Cargando movimientos…',
        ),
        error: (_, _) => _DashboardState(
          message: 'No se pudieron cargar los movimientos.',
          retry: retry,
        ),
        data: (rows) {
          if (rows.isEmpty) {
            return const _DashboardState(
              icon: Icons.history_outlined,
              message: 'Todavía no hay movimientos registrados.',
            );
          }
          final sorted = [...rows]
            ..sort((a, b) {
              final left = _activityDate(a, simple);
              final right = _activityDate(b, simple);
              if (left == null) return right == null ? 0 : 1;
              if (right == null) return -1;
              return right.compareTo(left);
            });
          return Column(
            children: [
              for (final movement in sorted.take(5))
                _MovementRow(
                  movement: movement,
                  simple: simple,
                  snapshot: snapshot?.hasError == false
                      ? snapshot?.valueOrNull
                      : null,
                ),
            ],
          );
        },
      ),
    );
    final expiryCard = WarehouseBentoCard(
      title: 'Vencimientos',
      subtitle: 'De hoy a los próximos 30 días',
      action: TextButton(
        onPressed: () => _open(context, RouteNames.LOTS),
        child: const Text('Ver lotes'),
      ),
      child: upcoming == null
          ? const _DashboardState(
              icon: Icons.event_note_outlined,
              message: 'El resumen por sucursal no está disponible. Consulta los lotes en Recepciones.',
            )
          : upcoming.when(
              skipLoadingOnRefresh: false,
              loading: () => const _DashboardState(
                loading: true,
                message: 'Consultando fechas…',
              ),
              error: (_, _) => _DashboardState(
                message: 'No se pudieron consultar los vencimientos.',
                retry: retry,
              ),
              data: (rows) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rows.isEmpty)
                    const _DashboardState(
                      icon: Icons.event_available_outlined,
                      message: 'Sin vencimientos registrados en este período.',
                    ),
                  for (final lot in rows.take(4))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.event_outlined,
                        color: AppTheme.colors(context).warning,
                      ),
                      title: Text(
                        '${lot['numero_lote'] ?? 'Lote sin referencia'}',
                      ),
                      subtitle: Text(
                        '${_name(products?.valueOrNull, lot['id_producto'], 'nombre')}\n'
                        '${_dateLabel(_expiry(lot)!)}',
                      ),
                      isThreeLine: true,
                    ),
                  const SizedBox(height: AppTheme.spaceSM),
                  Text(
                    'Solo lotes con fecha válida. Las fechas no registradas requieren revisión.',
                    style: AppTheme.styles(context).supportingText,
                  ),
                ],
              ),
            ),
    );

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: const CustomAppBar(title: 'Almacén', role: UserRole.WAREHOUSE),
      body: RefreshIndicator(
        onRefresh: () async {
          await AsyncValue.guard(refresh);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppTheme.pagePadding,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppTheme.spaceMD,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Almacén',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppTheme.spaceXS),
                    const Text(
                      'Inventario, movimientos y vencimientos en un solo lugar.',
                    ),
                  ],
                ),
                IconButton(
                  onPressed: retry,
                  tooltip: 'Actualizar dashboard',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceLG),
            AdaptiveClinicalPanels(
              minPanelWidth: 150,
              maxColumns: 4,
              children: metrics,
            ),
            const SizedBox(height: AppTheme.spaceLG),
            WarehouseBentoCard(
              title: 'Gestiona tu almacén',
              subtitle: 'Accede a tus operaciones y consultas habituales.',
              accent: true,
              child: Wrap(
                spacing: AppTheme.spaceMD,
                runSpacing: AppTheme.spaceMD,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        _open(context, RouteNames.REGISTER_MOVEMENT),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo movimiento'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(context, RouteNames.WAREHOUSE_STOCK),
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: const Text('Consultar inventario'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(context, RouteNames.INVENTORY_QR),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Leer etiqueta QR'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceLG),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                if (constraints.maxWidth < 850 * scale) {
                  return Column(
                    children: [
                      activityCard,
                      const SizedBox(height: AppTheme.spaceLG),
                      expiryCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: activityCard),
                    const SizedBox(width: AppTheme.spaceLG),
                    Expanded(flex: 2, child: expiryCard),
                  ],
                );
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),
            WarehouseBentoCard(
              title: 'Explorar almacén',
              child: Wrap(
                spacing: AppTheme.spaceMD,
                runSpacing: AppTheme.spaceSM,
                children: [
                  for (final link in [
                    (
                      label: 'Productos',
                      icon: Icons.category_outlined,
                      route: RouteNames.INVENTORY_LIST,
                    ),
                    (
                      label: 'Lotes',
                      icon: Icons.layers_outlined,
                      route: RouteNames.LOTS,
                    ),
                    (
                      label: 'Operaciones',
                      icon: Icons.history,
                      route: RouteNames.WAREHOUSE_HISTORY,
                    ),
                    (
                      label: 'Registrar producto',
                      icon: Icons.add_circle_outline,
                      route: RouteNames.REGISTER_PRODUCT,
                    ),
                    (
                      label: 'Ubicaciones',
                      icon: Icons.warehouse_outlined,
                      route: RouteNames.SHELVES,
                    ),
                    if (!simple)
                      (
                        label: 'Reposición',
                        icon: Icons.add_shopping_cart,
                        route: RouteNames.WAREHOUSE_REPLENISHMENT,
                      ),
                  ])
                    TextButton.icon(
                      onPressed: () => _open(context, link.route),
                      icon: Icon(link.icon),
                      label: Text(link.label),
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

_Rows _rows(Map<String, dynamic> data, String key) =>
    List<Map<String, dynamic>>.from(data[key] as List);

String _two(int value) => value.toString().padLeft(2, '0');

String _dateLabel(DateTime date) =>
    '${_two(date.day)}/${_two(date.month)}/${date.year}';

DateTime? _expiry(Map<String, dynamic> lot) {
  final raw = '${lot['fecha_vencimiento']}';
  final date = DateTime.tryParse(raw);
  if (date == null || raw.length < 10) return null;
  // Reject dates normalized by DateTime, such as February 30.
  if ('${date.year}-${_two(date.month)}-${_two(date.day)}' !=
      raw.substring(0, 10)) {
    return null;
  }
  return DateUtils.dateOnly(date);
}

DateTime? _activityDate(
  Map<String, dynamic> row,
  bool simple,
) => DateTime.tryParse(
  '${simple ? row['creado_en'] ?? row['fecha_operacion'] : row['solicitado_en']}',
);

String _name(_Rows? rows, dynamic id, String key) =>
    rows?.where((row) => row['id'] == id).firstOrNull?[key]?.toString() ??
    (id?.toString() ?? 'No registrado');

void _open(BuildContext context, String route) =>
    Navigator.pushNamed(context, route);

Widget _metric(
  String label,
  IconData icon,
  AsyncValue<_Rows>? rows,
  String detail, {
  bool warning = false,
}) => WarehouseMetricCard(
  label: label,
  icon: icon,
  warning: warning,
  loading: rows?.isLoading == true,
  value: rows?.hasError == false && rows?.isLoading == false
      ? rows?.valueOrNull?.length
      : null,
  detail: rows?.hasError == true ? 'No se pudo cargar' : detail,
);

class _DashboardState extends StatelessWidget {
  const _DashboardState({
    required this.message,
    this.loading = false,
    this.retry,
    this.icon = Icons.cloud_off_outlined,
  });
  final String message;
  final bool loading;
  final VoidCallback? retry;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceLG),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (loading)
          const LinearProgressIndicator()
        else
          Icon(icon, color: AppTheme.colors(context).textSecondary),
        const SizedBox(height: AppTheme.spaceMD),
        Text(message),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Reintentar')),
      ],
    ),
  );
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({
    required this.movement,
    required this.simple,
    this.snapshot,
  });
  final Map<String, dynamic> movement;
  final bool simple;
  final Map<String, dynamic>? snapshot;

  @override
  Widget build(BuildContext context) {
    final m = movement;
    final date = DateTime.tryParse(
      '${simple ? m['fecha_operacion'] : m['solicitado_en']}',
    )?.toLocal();
    final lots = snapshot == null ? null : _rows(snapshot!, 'lotes');
    final lot = lots?.where((lot) => lot['id'] == m['lote_id']).firstOrNull;
    final products = snapshot == null ? null : _rows(snapshot!, 'productos');
    final locations = snapshot == null ? null : _rows(snapshot!, 'ubicaciones');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.swap_horiz, color: AppTheme.colors(context).primary),
      title: Text(
        '${m['tipo'] ?? 'Tipo no registrado'} · ${m['cantidad'] ?? 'Cantidad no registrada'}${m['estado'] == null ? '' : ' · ${m['estado']}'}',
      ),
      subtitle: Text(
        [
          if (simple) _name(products, lot?['id_producto'], 'nombre'),
          if (m['lote_id'] != null)
            'Lote: ${lot?['numero_lote'] ?? m['lote_id']}',
          date == null
              ? 'Fecha no registrada'
              : '${_dateLabel(date)} ${_two(date.hour)}:${_two(date.minute)}',
          '${_name(locations, m['origen_id'], 'codigo')} → ${_name(locations, m['destino_id'], 'codigo')}',
          if (m['motivo'] != null) '${m['motivo']}',
          if (m['especificaciones'] != null) '${m['especificaciones']}',
          if (m['ejecutado_por'] != null || m['solicitado_por'] != null)
            'Responsable: ${m['ejecutado_por'] ?? m['solicitado_por']}',
        ].join('\n'),
      ),
      onTap: () => _open(context, RouteNames.WAREHOUSE_HISTORY),
    );
  }
}
