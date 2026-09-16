/// ═════════════════════════════════════════════
/// FILE: appointment_model.dart
/// PURPOSE: Modelo de datos para la entidad Cita (tabla public.citas)
/// STATUS: READY
/// NEXT PHASE: Estado de asistencia y agenda del día en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Cita médica de un paciente (fecha, hora y motivo).
class Appointment {
  final String id;
  final String patientId;
  final DateTime fecha;
  final String hora;
  final String? motivo;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  Appointment({
    required this.id,
    required this.patientId,
    required this.fecha,
    required this.hora,
    this.motivo,
    this.fechaCreacion,
    this.fechaActualizacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(patientId.isNotEmpty, 'El patientId es obligatorio');
    assert(hora.isNotEmpty, 'La hora de la cita es obligatoria');
  }

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: json['id'] as String? ?? '',
      patientId: json['paciente_id'] as String? ?? '',
      fecha: DateTime.tryParse(json['fecha'] as String? ?? '') ??
          DateTime(2000, 1, 1),
      hora: json['hora'] as String? ?? '',
      motivo: json['motivo'] as String?,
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
      'paciente_id': patientId,
      'fecha': fecha.toIso8601String(),
      'hora': hora,
      'motivo': motivo,
    };
  }
}