/// ═════════════════════════════════════════════
/// FILE: warehouse_home_screen.dart
/// PURPOSE: Pantalla principal para el rol WAREHOUSE (Almacén e Inventario)
/// STATUS: READY
/// NEXT PHASE: Alertas de stock crítico y movimientos de salida/ajuste en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/lot_provider.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

/// Umbral de días para considerar un lote próximo a vencer.
const int _expiryWarningDays = 30;

class WarehouseHomeScreen extends ConsumerWidget {
  /// ─────────────────────────────────────
  /// SCREEN: WarehouseHomeScreen
  /// PURPOSE: Panel principal de gestión de inventario y almacén
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const WarehouseHomeScreen({super.key});

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inventory = ref.watch(inventoryProvider).valueOrNull ?? [];
    final lots = ref.watch(lotsProvider).valueOrNull ?? [];

    final totalProductos = inventory.length;
    final totalLotes = lots.length;
    final porVencer = lots.where((lot) {
      final exp = lot.fechaVencimiento;
      if (exp == null) return false;
      final days = exp.difference(DateTime.now()).inDays;
      return days >= 0 && days <= _expiryWarningDays;
    }).length;

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Módulo Almacén',
        role: UserRole.WAREHOUSE,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(inventoryProvider.notifier).refresh();
          await ref.read(lotsProvider.notifier).refresh();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'RESUMEN DE INVENTARIO',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Productos',
                    value: '$totalProductos',
                    icon: Icons.inventory_2_rounded,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Lotes',
                    value: '$totalLotes',
                    icon: Icons.local_shipping_rounded,
                    color: AppTheme.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Por vencer',
                    value: '$porVencer',
                    icon: Icons.event_available_rounded,
                    color: porVencer > 0 ? AppTheme.warning : AppTheme.success,
                  ),
                ),
              ],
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
            _MenuTile(
              icon: Icons.inventory_2_rounded,
              title: 'Catálogo de Inventario',
              subtitle: 'Ver productos, stock y vencimientos',
              route: RouteNames.INVENTORY_LIST,
            ),
            const Divider(),
            _MenuTile(
              icon: Icons.add_circle_outline,
              title: 'Registrar Producto',
              subtitle: 'Añadir producto al inventario',
              route: RouteNames.REGISTER_PRODUCT,
            ),
            const Divider(),
            _MenuTile(
              icon: Icons.local_shipping_rounded,
              title: 'Lotes y Entradas',
              subtitle: 'Registrar y dar seguimiento a lotes',
              route: RouteNames.LOTS,
            ),
            const Divider(),
            _MenuTile(
              icon: Icons.warehouse_rounded,
              title: 'Estanterías',
              subtitle: 'Administrar ubicaciones del almacén',
              route: RouteNames.SHELVES,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de métrica del resumen.
class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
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
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppTheme.primary),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 13),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: AppTheme.textMuted,
      ),
      onTap: () => Navigator.pushNamed(context, route),
    );
  }
}
