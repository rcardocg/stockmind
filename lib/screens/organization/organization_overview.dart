/// FILE: organization_overview.dart
/// PURPOSE: Tarjeta de resumen visual de la organización para el panel admin.
/// STATUS: READY
library;

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';

class OrganizationOverview extends StatelessWidget {
  const OrganizationOverview({
    super.key,
    required this.sites,
    required this.members,
    required this.available,
    this.loading = false,
    this.companyName,
    this.companyTipo,
    this.role,
    this.currentBranch,
    this.branches,
    this.onChangeBranch,
  });

  final List<Map<String, dynamic>> sites, members;
  final bool available, loading;
  final String? companyName, companyTipo, role, currentBranch;
  final List<Map<String, dynamic>>? branches;
  final VoidCallback? onChangeBranch;

  static String _tipoLabel(String? tipo) => switch (tipo) {
        'hospital' => 'Hospital',
        'clinica' => 'Clínica',
        'sanatorio' => 'Sanatorio',
        'laboratorio' => 'Laboratorio',
        'bodega' => 'Bodega',
        _ => tipo ?? 'Empresa',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppTheme.colors(context);

    final activeMemberCount = members
        .map((m) => m['usuario_id'])
        .whereType<String>()
        .toSet()
        .length;
    final siteCount = sites.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Encabezado de página ──────────────────────────────────────
        Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.spaceLG),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi organización',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Administración general de la organización.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        // ── Tarjeta de organización ───────────────────────────────────
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            child: loading && !available
                ? const SizedBox(
                    height: 72,
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icono
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                            ),
                            child: Icon(
                              Icons.business_rounded,
                              color: scheme.onPrimaryContainer,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: AppTheme.spaceMD),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  available
                                      ? (companyName ?? 'Organización')
                                      : 'Selecciona una empresa',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (available) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      _StatusChip(
                                        label: _tipoLabel(companyTipo),
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      _StatusChip(
                                        label: 'Activo',
                                        color: colors.success,
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (available) ...[
                        const SizedBox(height: AppTheme.spaceLG),
                        AdaptiveClinicalPanels(
                          maxColumns: 3,
                          minPanelWidth: 160,
                          children: [
                            _StatCell(
                              icon: Icons.apartment_rounded,
                              label: 'Sedes',
                              value: siteCount.toString(),
                            ),
                            _StatCell(
                              icon: Icons.groups_outlined,
                              label: 'Personal activo',
                              value: activeMemberCount.toString(),
                            ),
                            if (currentBranch != null)
                              _StatCell(
                                icon: Icons.location_on_outlined,
                                label: 'Sede activa',
                                value: currentBranch!,
                                valueStyle: const TextStyle(fontSize: 13),
                                trailing: onChangeBranch != null
                                    ? IconButton(
                                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                                        tooltip: 'Cambiar sede activa',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: onChangeBranch,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.icon,
    required this.label,
    required this.value,
    this.valueStyle,
    this.trailing,
  });
  final IconData icon;
  final String label, value;
  final TextStyle? valueStyle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colors(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceSM),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        style: (valueStyle ?? theme.textTheme.titleSmall)
                            ?.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
