import 'package:flutter/material.dart';

import 'route_names.dart';

/// Navigation sections for the warehouse module.
/// Mirrors the ClinicalSection pattern used in the clinic module.
enum WarehouseSection {
  home('Almacén', Icons.home_outlined, RouteNames.WAREHOUSE_HOME),
  inventario('Inventario', Icons.inventory_2_outlined, RouteNames.INVENTORY_LIST),
  detalles('Detalles', Icons.sensors_outlined, RouteNames.WAREHOUSE_DETALLES);

  const WarehouseSection(this.label, this.icon, this.route);
  final String label, route;
  final IconData icon;

  static WarehouseSection forRoute(String? route) {
    const inventarioRoutes = {
      RouteNames.INVENTORY_LIST,
      RouteNames.REGISTER_PRODUCT,
      RouteNames.INVENTORY_QR,
      RouteNames.SHELVES,
      RouteNames.SHELF_DETAIL,
      RouteNames.WAREHOUSE_STOCK,
    };
    const detallesRoutes = {
      RouteNames.WAREHOUSE_DETALLES,
      RouteNames.LOTS,
      RouteNames.WAREHOUSE_HISTORY,
      RouteNames.REGISTER_MOVEMENT,
      RouteNames.WAREHOUSE_REPLENISHMENT,
      RouteNames.LOTE_ENTRADA,
      RouteNames.LOTE_SALIDA,
    };
    if (inventarioRoutes.contains(route)) return inventario;
    if (detallesRoutes.contains(route)) return detalles;
    return home;
  }
}
