/// ═════════════════════════════════════════════
/// FILE: product_lot_model.dart
/// PURPOSE: Modelo de datos para lotes de productos (tabla public.lotes)
/// STATUS: READY
/// NEXT PHASE: Revisión documental de lotes históricos incompletos
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Lote de un producto de inventario almacenado en una estantería.
/// El lote identifica al fabricante; recepción y existencias conservan cantidades y ubicaciones.
class ProductLot {
  final String id;

  /// Id del producto de inventario (public.inventario).
  final String idProducto;

  /// Id de la estantería donde se guarda (public.estanterias). Nulo si no está asignado.
  final String? idEstanteria;

  /// Número o referencia del lote.
  final String numeroLote;
  final DateTime? fechaIngreso;

  /// Fecha de vencimiento del lote. Nulo si el producto no caduca.
  final DateTime? fechaVencimiento;

  /// Condiciones de almacenamiento requeridas (ej. "Frío 2–8 °C").
  final String? condicionesAlmacenamiento;
  final bool revisionPendiente;
  final bool bloqueado;

  ProductLot({
    required this.id,
    required this.idProducto,
    this.idEstanteria,
    required this.numeroLote,
    required this.fechaIngreso,
    this.fechaVencimiento,
    this.condicionesAlmacenamiento,
    this.revisionPendiente = true,
    this.bloqueado = false,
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
      fechaIngreso: DateTime.tryParse(json['fecha_ingreso'] as String? ?? ''),
      fechaVencimiento: json['fecha_vencimiento'] != null
          ? DateTime.tryParse(json['fecha_vencimiento'] as String)
          : null,
      revisionPendiente: json['revision_pendiente'] as bool? ?? true,
      bloqueado: json['bloqueado'] as bool? ?? false,
      condicionesAlmacenamiento: json['condiciones_almacenamiento'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'id_producto': idProducto,
      'id_estanteria': idEstanteria,
      'numero_lote': numeroLote,
      'fecha_ingreso': fechaIngreso?.toIso8601String(),
      'fecha_vencimiento': fechaVencimiento?.toIso8601String(),
      'condiciones_almacenamiento': condicionesAlmacenamiento,
      'revision_pendiente': revisionPendiente,
      'bloqueado': bloqueado,
    };
  }
}
