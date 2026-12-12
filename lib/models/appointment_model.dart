/// ═════════════════════════════════════════════
/// FILE: appointment_model.dart
/// PURPOSE: Modelo de datos para la entidad Cita médica (tabla public.citas)
/// STATUS: READY
/// NEXT PHASE: Vinculación con inventario de insumos utilizados
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Cita médica programada de un paciente.
class Appointment {
  final String id;
  final String patientId;
  final String especialidadId;
  final String? medicoId;
  final DateTime fechaCita;
  final String horaCita;
  final String? motivo;
  final String estado; // 'pendiente', 'triaje', 'en_atencion', 'atendida', 'cancelada'
  final String? consultaId;
  final String? sucursalId;
  final String? sucursalNombre;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  Appointment({
    required this.id,
    required this.patientId,
    required this.especialidadId,
    this.medicoId,
    required this.fechaCita,
    required this.horaCita,
    this.motivo,
    this.estado = 'pendiente',
    this.consultaId,
    this.sucursalId,
    this.sucursalNombre,
    this.fechaCreacion,
    this.fechaActualizacion,
  });

  /// Helper de compatibilidad para getters comunes
  DateTime get fecha => fechaCita;
  String get hora => horaCita;
  bool get isAtendida => estado == 'atendida';
  bool get isPendiente => estado == 'pendiente';
  bool get isTriaje => estado == 'triaje';
  bool get isEnAtencion => estado == 'en_atencion';
  bool get isCancelada => estado == 'cancelada';

  factory Appointment.fromJson(Map<String, dynamic> json) {
    // Compatibilidad en caso de lectura de columna fecha / fecha_cita
    final fechaRaw = json['fecha_cita'] ?? json['fecha'];
    final horaRaw = json['hora_cita'] ?? json['hora'] ?? '';

    return Appointment(
      id: json['id'] as String? ?? '',
      patientId: json['paciente_id'] as String? ?? '',
      especialidadId: json['especialidad_id'] as String? ?? '',
      medicoId: (json['medico_usuario_id'] ?? json['medico_id']) as String?,
      fechaCita: fechaRaw != null
          ? (DateTime.tryParse(fechaRaw as String) ?? DateTime(2000, 1, 1))
          : DateTime(2000, 1, 1),
      horaCita: horaRaw as String,
      motivo: json['motivo'] as String?,
      estado: json['estado'] as String? ?? 'pendiente',
      consultaId: json['consulta_id'] as String?,
      sucursalId: json['sucursal_id'] as String?,
      sucursalNombre:
          (json['sucursales'] as Map?)?['nombre'] as String?,
      fechaCreacion: json['fecha_creacion'] != null
          ? DateTime.tryParse(json['fecha_creacion'] as String)
          : null,
      fechaActualizacion: json['fecha_actualizacion'] != null
          ? DateTime.tryParse(json['fecha_actualizacion'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'paciente_id': patientId,
      'especialidad_id': especialidadId,
      'fecha_cita': '${fechaCita.year.toString().padLeft(4, '0')}-${fechaCita.month.toString().padLeft(2, '0')}-${fechaCita.day.toString().padLeft(2, '0')}',
      'hora_cita': horaCita,
      'motivo': motivo,
      'estado': estado,
      'consulta_id': consultaId,
    };
    if (medicoId != null) map['medico_usuario_id'] = medicoId;
    return map;
  }

  Appointment copyWith({
    String? id,
    String? patientId,
    String? especialidadId,
    String? medicoId,
    DateTime? fechaCita,
    String? horaCita,
    String? motivo,
    String? estado,
    String? consultaId,
    DateTime? fechaCreacion,
    DateTime? fechaActualizacion,
  }) {
    return Appointment(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      especialidadId: especialidadId ?? this.especialidadId,
      medicoId: medicoId ?? this.medicoId,
      fechaCita: fechaCita ?? this.fechaCita,
      horaCita: horaCita ?? this.horaCita,
      motivo: motivo ?? this.motivo,
      estado: estado ?? this.estado,
      consultaId: consultaId ?? this.consultaId,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaActualizacion: fechaActualizacion ?? this.fechaActualizacion,
    );
  }
}