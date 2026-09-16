/// ═════════════════════════════════════════════
/// FILE: patient_model.dart
/// PURPOSE: Modelo de datos para la entidad Paciente (tabla public.pacientes)
/// STATUS: READY
/// NEXT PHASE: Consultas, contactos de emergencia y archivos vinculados en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Paciente de la clínica (expediente y datos del embarazo).
class Patient {
  final String id;
  final String numeroExpediente;
  final String nombre;
  final String? email;
  final String? telefono;
  final DateTime? fechaNacimiento;
  final String? direccion;
  final String? tipoSangre;
  final String? estadoCivil;
  final String? profesion;
  final String? nit;
  final String? dpi;
  final String? seguroCompania;
  final String? seguroPoliza;
  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  Patient({
    required this.id,
    required this.numeroExpediente,
    required this.nombre,
    this.email,
    this.telefono,
    this.fechaNacimiento,
    this.direccion,
    this.tipoSangre,
    this.estadoCivil,
    this.profesion,
    this.nit,
    this.dpi,
    this.seguroCompania,
    this.seguroPoliza,
    this.fechaCreacion,
    this.fechaActualizacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(numeroExpediente.isNotEmpty, 'El número de expediente es obligatorio');
    assert(nombre.isNotEmpty, 'El nombre es obligatorio');
  }

  factory Patient.fromJson(Map<String, dynamic> json) {
    return Patient(
      id: json['id'] as String? ?? '',
      numeroExpediente: json['numero_expediente'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      email: json['email'] as String?,
      telefono: json['telefono'] as String?,
      fechaNacimiento: json['fecha_nacimiento'] != null
          ? DateTime.tryParse(json['fecha_nacimiento'] as String)
          : null,
      direccion: json['direccion'] as String?,
      tipoSangre: json['tipo_sangre'] as String?,
      estadoCivil: json['estado_civil'] as String?,
      profesion: json['profesion'] as String?,
      nit: json['nit'] as String?,
      dpi: json['dpi'] as String?,
      seguroCompania: json['seguro_compania'] as String?,
      seguroPoliza: json['seguro_poliza'] as String?,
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
      'numero_expediente': numeroExpediente,
      'nombre': nombre,
      'email': email,
      'telefono': telefono,
      'fecha_nacimiento': fechaNacimiento?.toIso8601String(),
      'direccion': direccion,
      'tipo_sangre': tipoSangre,
      'estado_civil': estadoCivil,
      'profesion': profesion,
      'nit': nit,
      'dpi': dpi,
      'seguro_compania': seguroCompania,
      'seguro_poliza': seguroPoliza,
    };
  }
}