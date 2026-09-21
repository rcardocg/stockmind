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

  Especialidad copyWith({String? nombre, bool? esEmergencia}) {
    return Especialidad(
      id: id,
      nombre: nombre ?? this.nombre,
      esEmergencia: esEmergencia ?? this.esEmergencia,
      createdAt: createdAt,
    );
  }

  /// Heurística temporal para gating de formularios por especialidad.
  /// Evita asumir que toda consulta es ginecológica: solo las
  /// especialidades cuyo nombre coincide son tratadas como gine/obst.
  bool get isGinecologia {
    final n = nombre.toLowerCase();
    return n.contains('gine') ||
        n.contains('obst') ||
        n.contains('mater') ||
        n.contains('perina');
  }

  /// Busca en una lista la especialidad marcada como emergencia.
  static Especialidad? findEmergencia(List<Especialidad> lista) {
    for (final e in lista) {
      if (e.esEmergencia) return e;
    }
    // Fallback por nombre si el flag no está seteado
    for (final e in lista) {
      final n = e.nombre.toLowerCase();
      if (n.contains('emerg') || n.contains('urgenc')) return e;
    }
    return null;
  }
}
