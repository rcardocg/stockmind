/// ═════════════════════════════════════════════
/// FILE: archivo_consulta_model.dart
/// PURPOSE: Modelo de datos para archivos adjuntos de una consulta (tabla public.archivos_consulta)
/// STATUS: READY
/// NEXT PHASE: Servicio CRUD y subida de archivos desde la app en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Entidad de Archivo adjunto a una consulta (URL + tipo + nombre).
class ArchivoConsulta {
  final String id;
  final String consultaId;
  final String urlArchivo;
  final String tipoArchivo;
  final String? nombreArchivo;
  final DateTime? fechaCreacion;

  ArchivoConsulta({
    required this.id,
    required this.consultaId,
    required this.urlArchivo,
    required this.tipoArchivo,
    this.nombreArchivo,
    this.fechaCreacion,
  }) {
    assert(id.isNotEmpty, 'El id no puede estar vacío');
    assert(consultaId.isNotEmpty, 'El consultaId es obligatorio');
    assert(urlArchivo.isNotEmpty, 'La URL del archivo es obligatoria');
    assert(tipoArchivo.isNotEmpty, 'El tipo de archivo es obligatorio');
  }

  factory ArchivoConsulta.fromJson(Map<String, dynamic> json) {
    return ArchivoConsulta(
      id: json['id'] as String? ?? '',
      consultaId: json['consulta_id'] as String? ?? '',
      urlArchivo: json['url_archivo'] as String? ?? '',
      tipoArchivo: json['tipo_archivo'] as String? ?? '',
      nombreArchivo: json['nombre_archivo'] as String?,
      fechaCreacion: json['fecha_creacion'] != null
          ? DateTime.tryParse(json['fecha_creacion'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'consulta_id': consultaId,
      'url_archivo': urlArchivo,
      'tipo_archivo': tipoArchivo,
      'nombre_archivo': nombreArchivo,
    };
  }
}