/// FILE: organization_overview.dart
/// PURPOSE: Resumen visual de los datos ya cargados de la organización.
/// STATUS: READY
library;

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/warehouse_bento.dart';

class OrganizationOverview extends StatelessWidget {
  const OrganizationOverview({
    super.key,
    required this.sites,
    required this.members,
    required this.available,
    this.loading = false,
    this.companyName,
    this.role,
  });

  final List<Map<String, dynamic>> sites, members;
  final bool available, loading;
  final String? companyName, role;

  @override
  Widget build(BuildContext context) {
    final typed = sites.every((s) => s['tipo_sede'] != null);
    final warehouses = sites.where((s) => s['tipo_sede'] == 'bodega').length;
    final people = members
        .map((m) => m['usuario_id'])
        .whereType<String>()
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: AppTheme.bentoDecoration(context, accent: true),
          padding: const EdgeInsets.all(AppTheme.spaceLG),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.business_rounded,
                color: AppTheme.colors(context).primary,
                size: 32,
              ),
              const SizedBox(height: AppTheme.spaceMD),
              Text(
                'Mi organización',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppTheme.spaceSM),
              Text(
                'Administra las sedes, el equipo y la configuración de tu empresa.',
                style: AppTheme.styles(context).supportingText,
              ),
              if (companyName != null &&
                  ApplicationShellScope.maybeOf(context)?.showOrganization !=
                      true) ...[
                const SizedBox(height: AppTheme.spaceMD),
                Text(
                  companyName!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
              if (role != null) ...[
                const SizedBox(height: AppTheme.spaceSM),
                Text(
                  'Perfil: $role',
                  style: AppTheme.styles(context).supportingText,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceMD),
        AdaptiveClinicalPanels(
          maxColumns: 3,
          minPanelWidth: 220,
          children: [
            WarehouseMetricCard(
              label: 'Clínicas y sucursales',
              icon: Icons.apartment_rounded,
              value: available && typed ? sites.length - warehouses : null,
              loading: loading,
              detail: !available
                  ? 'Selecciona una empresa para ver el resumen.'
                  : !typed
                  ? '${sites.length} sedes activas · tipo no disponible'
                  : 'Sedes activas de la empresa, excluye bodegas.',
            ),
            WarehouseMetricCard(
              label: 'Personal',
              icon: Icons.groups_outlined,
              value: available ? people.length : null,
              loading: loading,
              detail: 'Personas con membresía activa visibles en esta carga; puede ser una lista parcial.',
            ),
            WarehouseMetricCard(
              label: 'Bodegas',
              icon: Icons.warehouse_outlined,
              value: available && typed ? warehouses : null,
              loading: loading,
              detail: !available
                  ? 'Sin datos de empresa cargados.'
                  : !typed
                  ? 'El servicio no informa el tipo de todas las sedes.'
                  : 'Sedes activas registradas como bodega.',
            ),
          ],
        ),
      ],
    );
  }
}
