/// ═════════════════════════════════════════════
/// FILE: especialidad_model.dart
/// PURPOSE: Modelo de datos para Especialidades clínicas (tabla public.especialidades)
/// STATUS: READY
/// NEXT PHASE: Catálogo dinámico y roles médicos por especialidad
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Especialidad médica clínica.
class Especialidad {
  final String id;
  final String nombre;
  final bool esEmergencia;
  final DateTime? createdAt;

  Especialidad({
    required this.id,
    required this.nombre,
    this.esEmergencia = false,
    this.createdAt,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(nombre.isNotEmpty, 'El nombre de la especialidad es obligatorio');
  }

  factory Especialidad.fromJson(Map<String, dynamic> json) {
    return Especialidad(
      id: json['id'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      esEmergencia: json['es_emergencia'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
      'es_emergencia': esEmergencia,
    };
  }
}
