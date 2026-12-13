/// ═════════════════════════════════════════════
/// FILE: shelf_compartment_model.dart
/// PURPOSE: Modelo de datos para la configuración de compartimentos de estanterías IoT
/// STATUS: READY
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Configuración de un compartimento de una estantería física.
/// Almacenado en la tabla public.estante_compartimentos.
class ShelfCompartment {
  final String id;
  final String estanteriaId;

  /// Número de compartimento: 1 a 4.
  final int compartimento;

  /// Nombre del producto almacenado (ej. «Alcohol»).
  final String producto;

  /// ID del producto en la tabla inventario (opcional).
  final String? inventarioId;

  /// Peso de una unidad del producto en gramos.
  final double pesoUnidadG;

  /// Mínimo de unidades antes de alerta.
  final int minimoUnidades;

  /// Temperatura mínima permitida en °C (null = sin límite).
  final double? tempMinC;

  /// Temperatura máxima permitida en °C (null = sin límite).
  final double? tempMaxC;

  final DateTime? updatedAt;

  ShelfCompartment({
    required this.id,
    required this.estanteriaId,
    required this.compartimento,
    required this.producto,
    this.inventarioId,
    required this.pesoUnidadG,
    required this.minimoUnidades,
    this.tempMinC,
    this.tempMaxC,
    this.updatedAt,
  });

  factory ShelfCompartment.fromJson(Map<String, dynamic> json) {
    return ShelfCompartment(
      id: json['id'] as String? ?? '',
      estanteriaId: json['estanteria_id'] as String? ?? '',
      compartimento: json['compartimento'] as int? ?? 1,
      producto: json['producto'] as String? ?? '',
      inventarioId: json['inventario_id'] as String?,
      pesoUnidadG: (json['peso_unidad_g'] as num?)?.toDouble() ?? 0,
      minimoUnidades: json['minimo_unidades'] as int? ?? 1,
      tempMinC: (json['temp_min_c'] as num?)?.toDouble(),
      tempMaxC: (json['temp_max_c'] as num?)?.toDouble(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'estanteria_id': estanteriaId,
        'compartimento': compartimento,
        'producto': producto,
        'inventario_id': inventarioId,
        'peso_unidad_g': pesoUnidadG,
        'minimo_unidades': minimoUnidades,
        'temp_min_c': tempMinC,
        'temp_max_c': tempMaxC,
      };

  /// Peso mínimo de alerta en gramos: peso por unidad × mínimo de unidades.
  double get pesoMinimoG => pesoUnidadG * minimoUnidades;

  ShelfCompartment copyWith({
    String? producto,
    String? inventarioId,
    double? pesoUnidadG,
    int? minimoUnidades,
    Object? tempMinC = _sentinel,
    Object? tempMaxC = _sentinel,
  }) {
    return ShelfCompartment(
      id: id,
      estanteriaId: estanteriaId,
      compartimento: compartimento,
      producto: producto ?? this.producto,
      inventarioId: inventarioId ?? this.inventarioId,
      pesoUnidadG: pesoUnidadG ?? this.pesoUnidadG,
      minimoUnidades: minimoUnidades ?? this.minimoUnidades,
      tempMinC: tempMinC == _sentinel ? this.tempMinC : tempMinC as double?,
      tempMaxC: tempMaxC == _sentinel ? this.tempMaxC : tempMaxC as double?,
      updatedAt: updatedAt,
    );
  }
}

const Object _sentinel = Object();
