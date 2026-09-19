/// ═════════════════════════════════════════════
/// FILE: product_lot_model.dart
/// PURPOSE: Modelo de datos para lotes de productos (tabla public.lotes)
/// STATUS: READY
/// NEXT PHASE: Columna de cantidad por lote si se requiere stock unitario en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Lote de un producto de inventario almacenado en una estantería.
/// El stock de un producto se contabiliza por la cantidad de lotes activos.
class ProductLot {
  final String id;

  /// Id del producto de inventario (public.inventario).
  final String idProducto;

  /// Id de la estantería donde se guarda (public.estanterias). Nulo si no está asignado.
  final String? idEstanteria;

  /// Número o referencia del lote.
  final String numeroLote;
  final DateTime fechaIngreso;

  /// Fecha de vencimiento del lote. Nulo si el producto no caduca.
  final DateTime? fechaVencimiento;

  /// Condiciones de almacenamiento requeridas (ej. "Frío 2–8 °C").
  final String? condicionesAlmacenamiento;

  ProductLot({
    required this.id,
    required this.idProducto,
    this.idEstanteria,
    required this.numeroLote,
    required this.fechaIngreso,
    this.fechaVencimiento,
    this.condicionesAlmacenamiento,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(idProducto.isNotEmpty, 'El id del producto es obligatorio');
    assert(numeroLote.isNotEmpty, 'El número de lote es obligatorio');
  }

  factory ProductLot.fromJson(Map<String, dynamic> json) {
    return ProductLot(
      id: json['id'] as String? ?? '',
      idProducto: json['id_producto'] as String? ?? '',
      idEstanteria: json['id_estanteria'] as String?,
      numeroLote: json['numero_lote'] as String? ?? '',
      fechaIngreso: DateTime.tryParse(json['fecha_ingreso'] as String) ??
          DateTime.now(),
      fechaVencimiento: json['fecha_vencimiento'] != null
          ? DateTime.tryParse(json['fecha_vencimiento'] as String)
          : null,
      condicionesAlmacenamiento:
          json['condiciones_almacenamiento'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'id_producto': idProducto,
      'id_estanteria': idEstanteria,
      'numero_lote': numeroLote,
      'fecha_ingreso': fechaIngreso.toIso8601String(),
      'fecha_vencimiento': fechaVencimiento?.toIso8601String(),
      'condiciones_almacenamiento': condicionesAlmacenamiento,
    };
  }
}
