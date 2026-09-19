/// ═════════════════════════════════════════════
/// FILE: inventory_item_model.dart
/// PURPOSE: Modelo de datos para el catálogo de productos (tabla public.inventario)
/// STATUS: READY
/// NEXT PHASE: Stock derivado de lotes y alertas de vencimiento en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Producto del catálogo de inventario del almacén.
/// El stock de un producto se deriva del número de [ProductLot] activos asociados.
class InventoryItem {
  final String id;
  final String sku;

  /// Nombre descriptivo del producto (opcional; puede mostrarse el SKU).
  final String? nombre;

  /// Categoría del producto (ej. "Antibióticos", "Material quirúrgico").
  final String? categoria;
  final bool isActive;

  InventoryItem({
    required this.id,
    required this.sku,
    this.nombre,
    this.categoria,
    this.isActive = true,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(sku.isNotEmpty, 'El SKU es obligatorio');
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id'] as String? ?? '',
      sku: json['sku'] as String? ?? '',
      nombre: json['nombre'] as String?,
      categoria: json['categoria'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sku': sku,
      'nombre': nombre,
      'categoria': categoria,
      'is_active': isActive,
    };
  }

  /// Nombre legible del producto; usa el SKU como respaldo si no hay nombre.
  String get displayName => (nombre == null || nombre!.isEmpty) ? sku : nombre!;
}
