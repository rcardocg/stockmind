/// ═════════════════════════════════════════════
/// FILE: consulta_model.dart
/// PURPOSE: Modelo de datos para la entidad Consulta clínica (tabla public.consultas)
/// STATUS: READY
/// NEXT PHASE: Vinculación con inventario de insumos utilizados en la consulta
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Consulta clínica (Atención médica real, derivada de cita o de emergencia).
class Consulta {
  final String id;
  final String pacienteId;
  final String especialidadId;
  final String? medicoId;
  final String tipoConsulta; // 'cita' o 'emergencia'
  final DateTime fechaConsulta;

  // Ubicación física del paciente (habitación, box, camilla)
  final String? ubicacion;

  // Signos vitales / Triaje
  final String? presionArterial;
  final int? frecuenciaCardiaca;
  final double? temperatura;
  final double? peso;
  final double? altura;

  // Anamnesis / Historia
  final String? quejaPrincipal;
  final String? antecedentes;
  final String? alergias;
  final String? medicamentosActuales;

  // Diagnóstico y Tratamiento
  final String? diagnostico;
  final String? tratamiento;
  final String? observaciones;

  // Datos específicos de especialidad (Ginecología / Obstetricia en JSONB)
  final Map<String, dynamic>? datosAdicionales;
  final Map<String, dynamic>? referenciaDestino;
  final String? plantillaId;
  final int? plantillaVersion;
  final Map<String, dynamic>? plantillaSnapshot;

  // Seguimiento, Urgencias y Resultado
  final bool requiereSeguimiento;
  final DateTime? fechaSeguimiento;
  final bool esEmergenciaConfirmada;
  final String? resultado; // 'alta', 'seguimiento', 'derivacion'
  final String? derivadoAEspecialidadId;

  final DateTime? fechaCreacion;
  final DateTime? fechaActualizacion;

  Consulta({
    required this.id,
    required this.pacienteId,
    required this.especialidadId,
    this.medicoId,
    required this.tipoConsulta,
    required this.fechaConsulta,
    this.ubicacion,
    this.presionArterial,
    this.frecuenciaCardiaca,
    this.temperatura,
    this.peso,
    this.altura,
    this.quejaPrincipal,
    this.antecedentes,
    this.alergias,
    this.medicamentosActuales,
    this.diagnostico,
    this.tratamiento,
    this.observaciones,
    this.datosAdicionales,
    this.referenciaDestino,
    this.plantillaId,
    this.plantillaVersion,
    this.plantillaSnapshot,
    this.requiereSeguimiento = false,
    this.fechaSeguimiento,
    this.esEmergenciaConfirmada = false,
    this.resultado,
    this.derivadoAEspecialidadId,
    this.fechaCreacion,
    this.fechaActualizacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(pacienteId.isNotEmpty, 'El pacienteId es obligatorio');
    assert(especialidadId.isNotEmpty, 'La especialidad es obligatoria');
    assert(tipoConsulta.isNotEmpty, 'El tipo de consulta es obligatorio');
  }

  // ─────────────────────────────────────────
  // GETTERS DE COMPATIBILIDAD GINECOLÓGICA
  // Almacenados en el JSONB `datos_adicionales`
  // ─────────────────────────────────────────
  String? get g => datosAdicionales?['g']?.toString();
  String? get p => datosAdicionales?['p']?.toString();
  String? get a => datosAdicionales?['a']?.toString();
  String? get c => datosAdicionales?['c']?.toString();
  DateTime? get fpp {
    final raw = datosAdicionales?['fpp'];
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  String? get ur => datosAdicionales?['ur']?.toString();
  String? get alturaUterina => datosAdicionales?['altura_uterina']?.toString();
  String? get frecuenciaFetal =>
      datosAdicionales?['frecuencia_fetal']?.toString();
  String? get plan => observaciones;

  bool get isAlta => resultado == 'alta';
  bool get isSeguimiento => resultado == 'seguimiento' || requiereSeguimiento;
  bool get isDerivacion => resultado == 'derivacion';
  bool get isEmergencia => tipoConsulta == 'emergencia';

  factory Consulta.fromJson(Map<String, dynamic> json) {
    double? parseDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    return Consulta(
      id: json['id'] as String? ?? '',
      pacienteId: json['paciente_id'] as String? ?? '',
      especialidadId: json['especialidad_id'] as String? ?? '',
      medicoId: json['medico_id'] as String?,
      tipoConsulta: json['tipo_consulta'] as String? ?? 'cita',
      fechaConsulta:
          DateTime.tryParse(json['fecha_consulta'] as String? ?? '') ??
          DateTime(2000, 1, 1),
      ubicacion: json['ubicacion'] as String?,
      presionArterial: json['presion_arterial'] as String?,
      frecuenciaCardiaca: parseInt(json['frecuencia_cardiaca']),
      temperatura: parseDouble(json['temperatura']),
      peso: parseDouble(json['peso']),
      altura: parseDouble(json['altura']),
      quejaPrincipal: json['queja_principal'] as String?,
      antecedentes: json['antecedentes'] as String?,
      alergias: json['alergias'] as String?,
      medicamentosActuales: json['medicamentos_actuales'] as String?,
      diagnostico: json['diagnostico'] as String?,
      tratamiento: json['tratamiento'] as String?,
      observaciones: json['observaciones'] as String?,
      datosAdicionales: json['datos_adicionales'] is Map<String, dynamic>
          ? (json['datos_adicionales'] as Map<String, dynamic>)
          : null,
      referenciaDestino: json['referencia_destino'] is Map
          ? Map<String, dynamic>.from(json['referencia_destino'] as Map)
          : null,
      plantillaId: json['plantilla_id'] as String?,
      plantillaVersion: json['plantilla_version'] as int?,
      plantillaSnapshot: json['plantilla_snapshot'] is Map<String, dynamic>
          ? json['plantilla_snapshot'] as Map<String, dynamic>
          : null,
      requiereSeguimiento: json['requiere_seguimiento'] as bool? ?? false,
      fechaSeguimiento: json['fecha_seguimiento'] != null
          ? DateTime.tryParse(json['fecha_seguimiento'] as String)
          : null,
      esEmergenciaConfirmada:
          json['es_emergencia_confirmada'] as bool? ?? false,
      resultado: json['resultado'] as String?,
      derivadoAEspecialidadId: json['derivado_a_especialidad_id'] as String?,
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
      'especialidad_id': especialidadId,
      'medico_id': medicoId,
      'tipo_consulta': tipoConsulta,
      'fecha_consulta': fechaConsulta.toIso8601String(),
      'ubicacion': ubicacion,
      'presion_arterial': presionArterial,
      'frecuencia_cardiaca': frecuenciaCardiaca,
      'temperatura': temperatura,
      'peso': peso,
      'altura': altura,
      'queja_principal': quejaPrincipal,
      'antecedentes': antecedentes,
      'alergias': alergias,
      'medicamentos_actuales': medicamentosActuales,
      'diagnostico': diagnostico,
      'tratamiento': tratamiento,
      'observaciones': observaciones,
      'datos_adicionales': datosAdicionales,
      if (referenciaDestino != null) 'referencia_destino': referenciaDestino,
      'plantilla_id': plantillaId,
      'plantilla_version': plantillaVersion,
      'requiere_seguimiento': requiereSeguimiento,
      'fecha_seguimiento': fechaSeguimiento != null
          ? '${fechaSeguimiento!.year.toString().padLeft(4, '0')}-${fechaSeguimiento!.month.toString().padLeft(2, '0')}-${fechaSeguimiento!.day.toString().padLeft(2, '0')}'
          : null,
      'es_emergencia_confirmada': esEmergenciaConfirmada,
      'resultado': resultado,
      'derivado_a_especialidad_id': derivadoAEspecialidadId,
    };
  }

  Consulta copyWith({
    String? id,
    String? pacienteId,
    String? especialidadId,
    String? medicoId,
    String? tipoConsulta,
    DateTime? fechaConsulta,
    String? ubicacion,
    String? presionArterial,
    int? frecuenciaCardiaca,
    double? temperatura,
    double? peso,
    double? altura,
    String? quejaPrincipal,
    String? antecedentes,
    String? alergias,
    String? medicamentosActuales,
    String? diagnostico,
    String? tratamiento,
    String? observaciones,
    Map<String, dynamic>? datosAdicionales,
    Map<String, dynamic>? referenciaDestino,
    String? plantillaId,
    int? plantillaVersion,
    Map<String, dynamic>? plantillaSnapshot,
    bool? requiereSeguimiento,
    DateTime? fechaSeguimiento,
    bool? esEmergenciaConfirmada,
    String? resultado,
    String? derivadoAEspecialidadId,
    DateTime? fechaCreacion,
    DateTime? fechaActualizacion,
  }) {
    return Consulta(
      id: id ?? this.id,
      pacienteId: pacienteId ?? this.pacienteId,
      especialidadId: especialidadId ?? this.especialidadId,
      medicoId: medicoId ?? this.medicoId,
      tipoConsulta: tipoConsulta ?? this.tipoConsulta,
      fechaConsulta: fechaConsulta ?? this.fechaConsulta,
      ubicacion: ubicacion ?? this.ubicacion,
      presionArterial: presionArterial ?? this.presionArterial,
      frecuenciaCardiaca: frecuenciaCardiaca ?? this.frecuenciaCardiaca,
      temperatura: temperatura ?? this.temperatura,
      peso: peso ?? this.peso,
      altura: altura ?? this.altura,
      quejaPrincipal: quejaPrincipal ?? this.quejaPrincipal,
      antecedentes: antecedentes ?? this.antecedentes,
      alergias: alergias ?? this.alergias,
      medicamentosActuales: medicamentosActuales ?? this.medicamentosActuales,
      diagnostico: diagnostico ?? this.diagnostico,
      tratamiento: tratamiento ?? this.tratamiento,
      observaciones: observaciones ?? this.observaciones,
      datosAdicionales: datosAdicionales ?? this.datosAdicionales,
      referenciaDestino: referenciaDestino ?? this.referenciaDestino,
      plantillaId: plantillaId ?? this.plantillaId,
      plantillaVersion: plantillaVersion ?? this.plantillaVersion,
      plantillaSnapshot: plantillaSnapshot ?? this.plantillaSnapshot,
      requiereSeguimiento: requiereSeguimiento ?? this.requiereSeguimiento,
      fechaSeguimiento: fechaSeguimiento ?? this.fechaSeguimiento,
      esEmergenciaConfirmada:
          esEmergenciaConfirmada ?? this.esEmergenciaConfirmada,
      resultado: resultado ?? this.resultado,
      derivadoAEspecialidadId:
          derivadoAEspecialidadId ?? this.derivadoAEspecialidadId,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaActualizacion: fechaActualizacion ?? this.fechaActualizacion,
    );
  }
}
