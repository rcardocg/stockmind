/// ═════════════════════════════════════════════
/// FILE: contacto_emergencia_model.dart
/// PURPOSE: Modelo de datos para contactos de emergencia (tabla public.contactos_emergencia)
/// STATUS: READY
/// NEXT PHASE: Servicio CRUD de contacto de emergencia en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Contacto de Emergencia de un paciente (uno por paciente).
class ContactoEmergencia {
  final String id;
  final String pacienteId;
  final String nombre;
  final String telefono;
  final String? tipoSangre;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  ContactoEmergencia({
    required this.id,
    required this.pacienteId,
    required this.nombre,
    required this.telefono,
    this.tipoSangre,
    this.fechaCreacion,
    this.fechaActualizacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(pacienteId.isNotEmpty, 'El pacienteId es obligatorio');
    assert(nombre.isNotEmpty, 'El nombre es obligatorio');
    assert(telefono.isNotEmpty, 'El teléfono es obligatorio');
  }

  factory ContactoEmergencia.fromJson(Map<String, dynamic> json) {
    return ContactoEmergencia(
      id: json['id'] as String? ?? '',
      pacienteId: json['paciente_id'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      telefono: json['telefono'] as String? ?? '',
      tipoSangre: json['tipo_sangre'] as String?,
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
      'nombre': nombre,
      'telefono': telefono,
      'tipo_sangre': tipoSangre,
    };
  }
}