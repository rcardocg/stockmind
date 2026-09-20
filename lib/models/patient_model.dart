/// ═════════════════════════════════════════════
/// FILE: patient_model.dart
/// PURPOSE: Modelo de datos para la entidad Paciente (tabla public.pacientes)
/// STATUS: READY
/// NEXT PHASE: Contactos de emergencia y vinculación con seguro en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Paciente de la clínica (expediente centralizado del paciente).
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
  final bool isActive;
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
    this.isActive = true,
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
      isActive: json['is_active'] as bool? ?? true,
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
      'fecha_nacimiento': fechaNacimiento != null
          ? '${fechaNacimiento!.year.toString().padLeft(4, '0')}-${fechaNacimiento!.month.toString().padLeft(2, '0')}-${fechaNacimiento!.day.toString().padLeft(2, '0')}'
          : null,
      'direccion': direccion,
      'tipo_sangre': tipoSangre,
      'estado_civil': estadoCivil,
      'profesion': profesion,
      'nit': nit,
      'dpi': dpi,
      'seguro_compania': seguroCompania,
      'seguro_poliza': seguroPoliza,
      'is_active': isActive,
    };
  }

  Patient copyWith({
    String? id,
    String? numeroExpediente,
    String? nombre,
    String? email,
    String? telefono,
    DateTime? fechaNacimiento,
    String? direccion,
    String? tipoSangre,
    String? estadoCivil,
    String? profesion,
    String? nit,
    String? dpi,
    String? seguroCompania,
    String? seguroPoliza,
    bool? isActive,
    DateTime? fechaCreacion,
    DateTime? fechaActualizacion,
  }) {
    return Patient(
      id: id ?? this.id,
      numeroExpediente: numeroExpediente ?? this.numeroExpediente,
      nombre: nombre ?? this.nombre,
      email: email ?? this.email,
      telefono: telefono ?? this.telefono,
      fechaNacimiento: fechaNacimiento ?? this.fechaNacimiento,
      direccion: direccion ?? this.direccion,
      tipoSangre: tipoSangre ?? this.tipoSangre,
      estadoCivil: estadoCivil ?? this.estadoCivil,
      profesion: profesion ?? this.profesion,
      nit: nit ?? this.nit,
      dpi: dpi ?? this.dpi,
      seguroCompania: seguroCompania ?? this.seguroCompania,
      seguroPoliza: seguroPoliza ?? this.seguroPoliza,
      isActive: isActive ?? this.isActive,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaActualizacion: fechaActualizacion ?? this.fechaActualizacion,
    );
  }
}