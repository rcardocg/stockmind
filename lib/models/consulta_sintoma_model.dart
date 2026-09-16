/// ═════════════════════════════════════════════
/// FILE: consulta_sintoma_model.dart
/// PURPOSE: Modelo de datos para síntomas registrados en una consulta (tabla public.consulta_sintomas)
/// STATUS: READY
/// NEXT PHASE: Servicio CRUD de síntomas por consulta en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Síntoma asociado a una consulta (presente o ausente).
class ConsultaSintoma {
  final String id;
  final String consultaId;
  final String sintoma;
  final bool presente;
  final DateTime? fechaCreacion;

  ConsultaSintoma({
    required this.id,
    required this.consultaId,
    required this.sintoma,
    this.presente = true,
    this.fechaCreacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(consultaId.isNotEmpty, 'El consultaId es obligatorio');
    assert(sintoma.isNotEmpty, 'El síntoma es obligatorio');
  }

  factory ConsultaSintoma.fromJson(Map<String, dynamic> json) {
    return ConsultaSintoma(
      id: json['id'] as String? ?? '',
      consultaId: json['consulta_id'] as String? ?? '',
      sintoma: json['sintoma'] as String? ?? '',
      presente: json['presente'] as bool? ?? true,
      fechaCreacion: json['fecha_creacion'] != null
          ? DateTime.tryParse(json['fecha_creacion'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'consulta_id': consultaId,
      'sintoma': sintoma,
      'presente': presente,
    };
  }
}