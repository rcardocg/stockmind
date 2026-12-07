/// Models for the hospital census (chivo) module.
library;

class Hospitalizacion {
  final String id;
  final String empresaId;
  final String sucursalId;
  final String pacienteId;
  final String? camaId;
  final String? camaCodigo;
  final String? habitacionCodigo;
  final DateTime ingresoEn;
  final DateTime? egresoEn;
  final String? motivoIngreso;
  final String? medicoResponsableId;
  final bool isActive;
  final String? pacienteNombre;
  final String? pacienteExpediente;
  final String? diagnosticoPrincipal;
  final int pendientesActivos;

  const Hospitalizacion({
    required this.id,
    required this.empresaId,
    required this.sucursalId,
    required this.pacienteId,
    required this.ingresoEn,
    required this.isActive,
    required this.pendientesActivos,
    this.camaId,
    this.camaCodigo,
    this.habitacionCodigo,
    this.egresoEn,
    this.motivoIngreso,
    this.medicoResponsableId,
    this.pacienteNombre,
    this.pacienteExpediente,
    this.diagnosticoPrincipal,
  });

  factory Hospitalizacion.fromCenso(Map<String, dynamic> j) => Hospitalizacion(
    id: j['hospitalizacion_id'] as String,
    empresaId: j['empresa_id'] as String? ?? '',
    sucursalId: j['sucursal_id'] as String? ?? '',
    pacienteId: j['paciente_id'] as String,
    camaId: j['cama_id'] as String?,
    camaCodigo: j['cama_codigo'] as String?,
    habitacionCodigo: j['habitacion_codigo'] as String?,
    ingresoEn: DateTime.parse(j['ingreso_en'] as String),
    motivoIngreso: j['motivo_ingreso'] as String?,
    medicoResponsableId: j['medico_responsable_id'] as String?,
    isActive: true,
    pacienteNombre: j['paciente_nombre'] as String?,
    pacienteExpediente: j['paciente_expediente'] as String?,
    diagnosticoPrincipal: j['diagnostico_principal'] as String?,
    pendientesActivos: (j['pendientes_activos'] as num?)?.toInt() ?? 0,
  );

  String get ubicacion {
    if (camaCodigo == null) return 'Sin cama asignada';
    if (habitacionCodigo != null) return 'Hab. $habitacionCodigo · Cama $camaCodigo';
    return 'Cama $camaCodigo';
  }
}

class ChivoDiagnostico {
  final String id;
  final String hospitalizacionId;
  final String descripcion;
  final String? estado;
  final String? registradoPorNombre;
  final DateTime createdAt;

  const ChivoDiagnostico({
    required this.id,
    required this.hospitalizacionId,
    required this.descripcion,
    required this.createdAt,
    this.estado,
    this.registradoPorNombre,
  });

  factory ChivoDiagnostico.fromJson(Map<String, dynamic> j) => ChivoDiagnostico(
    id: j['id'] as String,
    hospitalizacionId: j['hospitalizacion_id'] as String,
    descripcion: j['descripcion'] as String,
    estado: j['estado'] as String?,
    registradoPorNombre: j['registrado_por_nombre'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

class ChivoSignosVitales {
  final String id;
  final String hospitalizacionId;
  final double? paSistolica;
  final double? paDiastolica;
  final double? frecuenciaCardiaca;
  final double? frecuenciaRespiratoria;
  final double? temperatura;
  final double? saturacionOxigeno;
  final DateTime medidoEn;
  final String? registradoPorNombre;

  const ChivoSignosVitales({
    required this.id,
    required this.hospitalizacionId,
    required this.medidoEn,
    this.paSistolica,
    this.paDiastolica,
    this.frecuenciaCardiaca,
    this.frecuenciaRespiratoria,
    this.temperatura,
    this.saturacionOxigeno,
    this.registradoPorNombre,
  });

  factory ChivoSignosVitales.fromJson(Map<String, dynamic> j) =>
      ChivoSignosVitales(
        id: j['id'] as String,
        hospitalizacionId: j['hospitalizacion_id'] as String,
        paSistolica: (j['pa_sistolica'] as num?)?.toDouble(),
        paDiastolica: (j['pa_diastolica'] as num?)?.toDouble(),
        frecuenciaCardiaca: (j['frecuencia_cardiaca'] as num?)?.toDouble(),
        frecuenciaRespiratoria:
            (j['frecuencia_respiratoria'] as num?)?.toDouble(),
        temperatura: (j['temperatura'] as num?)?.toDouble(),
        saturacionOxigeno: (j['saturacion_oxigeno'] as num?)?.toDouble(),
        medidoEn: DateTime.parse(j['medido_en'] as String),
        registradoPorNombre: j['registrado_por_nombre'] as String?,
      );

  String get resumen {
    final parts = <String>[];
    if (paSistolica != null && paDiastolica != null) {
      parts.add('PA ${paSistolica!.toInt()}/${paDiastolica!.toInt()}');
    }
    if (frecuenciaCardiaca != null) parts.add('FC ${frecuenciaCardiaca!.toInt()}');
    if (temperatura != null) parts.add('T° ${temperatura!.toStringAsFixed(1)}°C');
    if (saturacionOxigeno != null) parts.add('SpO₂ ${saturacionOxigeno!.toInt()}%');
    return parts.isEmpty ? 'Sin datos' : parts.join(' · ');
  }
}

class ChivoLaboratorio {
  final String id;
  final String hospitalizacionId;
  final String nombreEstudio;
  final String? resultado;
  final String? unidad;
  final DateTime? fechaMuestra;
  final String? observaciones;
  final DateTime createdAt;

  const ChivoLaboratorio({
    required this.id,
    required this.hospitalizacionId,
    required this.nombreEstudio,
    required this.createdAt,
    this.resultado,
    this.unidad,
    this.fechaMuestra,
    this.observaciones,
  });

  factory ChivoLaboratorio.fromJson(Map<String, dynamic> j) => ChivoLaboratorio(
    id: j['id'] as String,
    hospitalizacionId: j['hospitalizacion_id'] as String,
    nombreEstudio: j['nombre_estudio'] as String,
    resultado: j['resultado'] as String?,
    unidad: j['unidad'] as String?,
    fechaMuestra: j['fecha_muestra'] != null
        ? DateTime.tryParse(j['fecha_muestra'] as String)
        : null,
    observaciones: j['observaciones'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

class ChivoPendiente {
  final String id;
  final String hospitalizacionId;
  final String descripcion;
  final String estado;
  final DateTime? venceEn;
  final DateTime createdAt;
  final DateTime? completedAt;

  const ChivoPendiente({
    required this.id,
    required this.hospitalizacionId,
    required this.descripcion,
    required this.estado,
    required this.createdAt,
    this.venceEn,
    this.completedAt,
  });

  factory ChivoPendiente.fromJson(Map<String, dynamic> j) => ChivoPendiente(
    id: j['id'] as String,
    hospitalizacionId: j['hospitalizacion_id'] as String,
    descripcion: j['descripcion'] as String,
    estado: j['estado'] as String? ?? 'pending',
    venceEn: j['vence_en'] != null
        ? DateTime.tryParse(j['vence_en'] as String)
        : null,
    createdAt: DateTime.parse(j['created_at'] as String),
    completedAt: j['completed_at'] != null
        ? DateTime.tryParse(j['completed_at'] as String)
        : null,
  );

  bool get activo => estado == 'pending' || estado == 'in_progress';
}

class ChivoProcedimiento {
  final String id;
  final String hospitalizacionId;
  final String descripcion;
  final DateTime realizadoEn;
  final List<Map<String, String>> medicos;

  const ChivoProcedimiento({
    required this.id,
    required this.hospitalizacionId,
    required this.descripcion,
    required this.realizadoEn,
    this.medicos = const [],
  });

  factory ChivoProcedimiento.fromJson(Map<String, dynamic> j) =>
      ChivoProcedimiento(
        id: j['id'] as String,
        hospitalizacionId: j['hospitalizacion_id'] as String,
        descripcion: j['descripcion'] as String,
        realizadoEn: DateTime.parse(j['realizado_en'] as String),
        medicos: (j['medicos'] as List<dynamic>?)
                ?.map((m) => Map<String, String>.from(m as Map))
                .toList() ??
            [],
      );
}

class ChivoMedico {
  final String medicoId;
  final String nombre;
  final String? email;
  final bool esResponsable;
  final DateTime? ultimaActividad;

  const ChivoMedico({
    required this.medicoId,
    required this.nombre,
    required this.esResponsable,
    this.email,
    this.ultimaActividad,
  });

  factory ChivoMedico.fromJson(Map<String, dynamic> j) => ChivoMedico(
    medicoId: j['medico_id'] as String,
    nombre: j['nombre'] as String? ?? 'Médico',
    email: (j['email'] as String?)?.isNotEmpty == true ? j['email'] as String : null,
    esResponsable: j['es_responsable'] as bool? ?? false,
    ultimaActividad: j['ultima_actividad'] != null
        ? DateTime.tryParse(j['ultima_actividad'] as String)
        : null,
  );
}

class TurnoMedico {
  final String id;
  final String empresaId;
  final String medicoId;
  final String? medicoNombre;
  final DateTime? inicioEn;
  final DateTime? finEn;
  final String estado;

  const TurnoMedico({
    required this.id,
    required this.empresaId,
    required this.medicoId,
    required this.estado,
    this.medicoNombre,
    this.inicioEn,
    this.finEn,
  });

  factory TurnoMedico.fromJson(Map<String, dynamic> j) => TurnoMedico(
    id: j['id'] as String,
    empresaId: j['empresa_id'] as String,
    medicoId: j['medico_id'] as String,
    medicoNombre: j['medico_nombre'] as String?,
    inicioEn: j['inicio_en'] != null
        ? DateTime.tryParse(j['inicio_en'] as String)
        : null,
    finEn: j['fin_en'] != null ? DateTime.tryParse(j['fin_en'] as String) : null,
    estado: j['estado'] as String? ?? 'scheduled',
  );

  bool get activo => estado == 'active';
}
