/// ═════════════════════════════════════════════
/// FILE: consulta_model.dart
/// PURPOSE: Modelo de datos para la entidad Consulta obstétrica (tabla public.consultas)
/// STATUS: READY
/// NEXT PHASE: CRUD parcial de consultas y pantalla de expediente en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Consulta clínica de un paciente (control prenatal).
class Consulta {
  final String id;
  final String pacienteId;
  final DateTime fechaConsulta;
  final String? g;
  final String? p;
  final String? a;
  final String? c;
  final DateTime? fpp;
  final String? ur;
  final String? peso;
  final String? presionArterial;
  final String? alturaUterina;
  final String? frecuenciaFetal;
  final String? diagnostico;
  final String? tratamiento;
  final String? plan;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  Consulta({
    required this.id,
    required this.pacienteId,
    required this.fechaConsulta,
    this.g,
    this.p,
    this.a,
    this.c,
    this.fpp,
    this.ur,
    this.peso,
    this.presionArterial,
    this.alturaUterina,
    this.frecuenciaFetal,
    this.diagnostico,
    this.tratamiento,
    this.plan,
    this.fechaCreacion,
    this.fechaActualizacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(pacienteId.isNotEmpty, 'El pacienteId es obligatorio');
  }

  factory Consulta.fromJson(Map<String, dynamic> json) {
    return Consulta(
      id: json['id'] as String? ?? '',
      pacienteId: json['paciente_id'] as String? ?? '',
      fechaConsulta: DateTime.tryParse(json['fecha_consulta'] as String? ?? '') ??
          DateTime(2000, 1, 1),
      g: json['g'] as String?,
      p: json['p'] as String?,
      a: json['a'] as String?,
      c: json['c'] as String?,
      fpp: json['fpp'] != null ? DateTime.tryParse(json['fpp'] as String) : null,
      ur: json['ur'] as String?,
      peso: json['peso'] as String?,
      presionArterial: json['presion_arterial'] as String?,
      alturaUterina: json['altura_uterina'] as String?,
      frecuenciaFetal: json['frecuencia_fetal'] as String?,
      diagnostico: json['diagnostico'] as String?,
      tratamiento: json['tratamiento'] as String?,
      plan: json['plan'] as String?,
      fechaCreacion: json['fecha_creacion'] != null
          ? DateTime.tryParse(json['fecha_creacion'] as String)
          : null,
      fechaActualizacion: json['fecha_actualizacion'] != null
          ? DateTime.tryParse(json['fecha_actualizacion'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'paciente_id': pacienteId,
      'fecha_consulta': fechaConsulta.toIso8601String(),
      'g': g,
      'p': p,
      'a': a,
      'c': c,
      'fpp': fpp?.toIso8601String(),
      'ur': ur,
      'peso': peso,
      'presion_arterial': presionArterial,
      'altura_uterina': alturaUterina,
      'frecuencia_fetal': frecuenciaFetal,
      'diagnostico': diagnostico,
      'tratamiento': tratamiento,
      'plan': plan,
    };
  }
}