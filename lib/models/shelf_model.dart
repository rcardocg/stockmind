/// ═════════════════════════════════════════════
/// FILE: shelf_model.dart
/// PURPOSE: Modelo de datos para estanterías físicas del almacén (tabla public.estanterias)
/// STATUS: READY
/// NEXT PHASE: Validar capacidad y ubicaciones múltiples por estantería en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Estantería física donde se almacenan los lotes de productos.
class Shelf {
  final String id;

  /// Código identificador de la estantería (ej. "EST-A-01").
  final String codigo;
  final bool isActive;

  Shelf({
    required this.id,
    required this.codigo,
    this.isActive = true,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(codigo.isNotEmpty, 'El código de estantería es obligatorio');
  }

  factory Shelf.fromJson(Map<String, dynamic> json) {
    return Shelf(
      id: json['id'] as String? ?? '',
      codigo: json['codigo'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'codigo': codigo,
      'is_active': isActive,
    };
  }
}
