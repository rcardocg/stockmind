import 'package:flutter/material.dart';

import 'route_names.dart';

/// Secciones del módulo de administrador de empresa.
enum AdminSection {
  organizacion(
    'Mi organización',
    Icons.business_outlined,
    RouteNames.ADMIN_DASHBOARD,
  );
  // TODO: habilitar cuando estén listas
  // consultas(
  //   'Consultas',
  //   Icons.calendar_month_outlined,
  //   RouteNames.adminConsultas,
  // ),
  // movimientos(
  //   'Bodega',
  //   Icons.swap_horiz_rounded,
  //   RouteNames.adminMovimientos,
  // );

  const AdminSection(this.label, this.icon, this.route);
  final String label, route;
  final IconData icon;

  static AdminSection forRoute(String? route) {
    return values.where((s) => s.route == route).firstOrNull ?? organizacion;
  }
}
