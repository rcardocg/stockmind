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
/// El stock se consulta en stock_inventario; los lotes no representan cantidades.
class InventoryItem {
  final String id;
  final String sku;

  /// Nombre descriptivo del producto (opcional; puede mostrarse el SKU).
  final String? nombre;

  /// Categoría del producto (ej. "Antibióticos", "Material quirúrgico").
  final String? categoria;
  final bool isActive;
  final String tipo;
  final bool requiereLote;
  final bool requiereVencimiento;
  final bool seguimientoIndividual;
  final String unidadBase;
  final List<String> condiciones;
  final double? espacioUnitario;
  final int diasAlerta;
  final int diasReposicion;
  final double stockSeguridad;
  final double? stockMaximo;
  final int coberturaDias;
  final int criticidad;

  InventoryItem({
    required this.id,
    required this.sku,
    this.nombre,
    this.categoria,
    this.isActive = true,
    this.tipo = 'pendiente_revision',
    this.requiereLote = false,
    this.requiereVencimiento = false,
    this.seguimientoIndividual = false,
    this.unidadBase = 'unidad',
    this.condiciones = const [],
    this.espacioUnitario,
    this.diasAlerta = 30,
    this.diasReposicion = 0,
    this.stockSeguridad = 0,
    this.stockMaximo,
    this.coberturaDias = 30,
    this.criticidad = 1,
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
      tipo: json['tipo'] as String? ?? 'pendiente_revision',
      requiereLote: json['requiere_lote'] as bool? ?? false,
      requiereVencimiento: json['requiere_vencimiento'] as bool? ?? false,
      seguimientoIndividual: json['seguimiento_individual'] as bool? ?? false,
      unidadBase: json['unidad_base'] as String? ?? 'unidad',
      condiciones: List<String>.from(json['condiciones'] as List? ?? []),
      espacioUnitario: (json['espacio_unitario'] as num?)?.toDouble(),
      diasAlerta: json['dias_alerta'] as int? ?? 30,
      diasReposicion: json['dias_reposicion'] as int? ?? 0,
      stockSeguridad: (json['stock_seguridad'] as num?)?.toDouble() ?? 0,
      stockMaximo: (json['stock_maximo'] as num?)?.toDouble(),
      coberturaDias: json['cobertura_dias'] as int? ?? 30,
      criticidad: json['criticidad'] as int? ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sku': sku,
      'nombre': nombre,
      'categoria': categoria,
      'is_active': isActive,
      'tipo': tipo,
      'requiere_lote': requiereLote,
      'requiere_vencimiento': requiereVencimiento,
      'seguimiento_individual': seguimientoIndividual,
      'unidad_base': unidadBase,
      'condiciones': condiciones,
      'espacio_unitario': espacioUnitario,
      'dias_alerta': diasAlerta,
      'dias_reposicion': diasReposicion,
      'stock_seguridad': stockSeguridad,
      'stock_maximo': stockMaximo,
      'cobertura_dias': coberturaDias,
      'criticidad': criticidad,
    };
  }

  /// Nombre legible del producto; usa el SKU como respaldo si no hay nombre.
  String get displayName => (nombre == null || nombre!.isEmpty) ? sku : nombre!;
}
