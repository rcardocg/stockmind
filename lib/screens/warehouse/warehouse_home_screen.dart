import 'simple_warehouse_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_flow_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/custom_app_bar.dart';

class WarehouseHomeScreen extends ConsumerWidget {
  const WarehouseHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consultationOnly = ref.watch(inventoryConsultationOnlyProvider);
    if (consultationOnly) return const SimpleWarehouseScreen();
    final receipts = consultationOnly
        ? null
        : ref.watch(inventoryFlowRowsProvider('recepciones'));
    final transfers = consultationOnly
        ? null
        : ref.watch(inventoryFlowRowsProvider('traslados'));
    final drafts = receipts?.valueOrNull
        ?.where((r) => r['estado'] == 'borrador')
        .length;
    final inTransit = transfers?.valueOrNull
        ?.where((t) => ['transito', 'parcial'].contains(t['estado']))
        .length;
    return Scaffold(
      appBar: const CustomAppBar(title: 'Almacén', role: UserRole.WAREHOUSE),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(inventoryFlowRowsProvider);
              if (consultationOnly) return;
              await Future.wait([
                ref.read(inventoryFlowRowsProvider('recepciones').future),
                ref.read(inventoryFlowRowsProvider('traslados').future),
              ]);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppTheme.pagePadding,
              children: [
                const Text(
                  'RESUMEN',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth < 380 ? 1 : 3;
                    final width =
                        (constraints.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final metric in const [
                          (
                            label: 'Productos',
                            icon: Icons.inventory_2_rounded,
                            color: AppTheme.primary,
                          ),
                          (
                            label: 'Lotes',
                            icon: Icons.local_shipping_rounded,
                            color: AppTheme.secondary,
                          ),
                          (
                            label: 'Por vencer',
                            icon: Icons.event_available_rounded,
                            color: AppTheme.warning,
                          ),
                        ])
                          SizedBox(
                            width: width,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      metric.icon,
                                      color: metric.color,
                                      size: 22,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      metric.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      'No disponible por sucursal',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                const Text(
                  'MÓDULOS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (consultationOnly)
                  const Text(OrganizationRepository.consultationNotice),
                if (receipts?.isLoading == true || transfers?.isLoading == true)
                  const LinearProgressIndicator(),
                if (receipts?.hasError == true || transfers?.hasError == true)
                  const ListTile(
                    leading: Icon(Icons.cloud_off_outlined),
                    title: Text('No se pudieron cargar los pendientes'),
                    subtitle: Text('Desliza hacia abajo para reintentar.'),
                  ),
                _MenuTile(
                  icon: Icons.move_to_inbox_outlined,
                  title: 'Recibir productos',
                  subtitle: drafts == null
                      ? 'Registrar recepción, revisar y ubicar'
                      : '$drafts borradores por revisar · Registrar recepción y ubicar',
                  route: RouteNames.LOTS,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'Existencias y salidas',
                  subtitle:
                      'Ver disponibilidad por ubicación · Registrar una salida',
                  route: RouteNames.WAREHOUSE_STOCK,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.local_shipping_outlined,
                  title: 'Trasladar productos',
                  subtitle: inTransit == null
                      ? 'Preparar, despachar y confirmar recepción'
                      : '$inTransit por recibir · Preparar y despachar traslados',
                  route: RouteNames.REGISTER_MOVEMENT,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.history,
                  title: 'Consultar historial',
                  subtitle: 'Movimientos, responsables y devoluciones',
                  route: RouteNames.WAREHOUSE_HISTORY,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.add_shopping_cart,
                  title: 'Reponer inventario',
                  subtitle: 'Revisar recomendaciones y pedidos confirmados',
                  route: RouteNames.WAREHOUSE_REPLENISHMENT,
                ),
                const SizedBox(height: 24),
                const Text(
                  'CATÁLOGO Y CONFIGURACIÓN',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                const Divider(),
                _MenuTile(
                  icon: Icons.category_outlined,
                  title: 'Productos',
                  subtitle: 'Crear o editar productos y sus requisitos',
                  route: RouteNames.INVENTORY_LIST,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.add_circle_outline,
                  title: 'Registrar producto',
                  subtitle: 'Abrir el formulario de registro',
                  route: RouteNames.REGISTER_PRODUCT,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.warehouse_outlined,
                  title: 'Ubicaciones',
                  subtitle: 'Estanterías, condiciones y capacidad',
                  route: RouteNames.SHELVES,
                ),
                const Divider(),
                _MenuTile(
                  icon: Icons.qr_code,
                  title: 'Etiquetas QR',
                  subtitle: 'Generar y leer etiquetas de lotes y estanterías',
                  route: RouteNames.INVENTORY_QR,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Entrada de menú de navegación del módulo.
class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: AppTheme.textMuted,
      ),
      onTap: () => Navigator.pushNamed(context, route),
    );
  }
}
