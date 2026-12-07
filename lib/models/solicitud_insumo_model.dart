library;

class SolicitudInsumo {
  final String id;
  final String empresaId;
  final String? sucursalId;
  final String? hospitalizacionId;
  final String? pacienteNombre;
  final String productoId;
  final String? productoNombre;
  final String? productoUnidad;
  final num cantidad;
  final String? unidad;
  final String? motivo;
  final String estado;
  final String? notasBodega;
  final String? solicitadoPor;
  final String? atendidoPor;
  final DateTime creadoEn;
  final DateTime actualizadoEn;

  const SolicitudInsumo({
    required this.id,
    required this.empresaId,
    this.sucursalId,
    this.hospitalizacionId,
    this.pacienteNombre,
    required this.productoId,
    this.productoNombre,
    this.productoUnidad,
    required this.cantidad,
    this.unidad,
    this.motivo,
    required this.estado,
    this.notasBodega,
    this.solicitadoPor,
    this.atendidoPor,
    required this.creadoEn,
    required this.actualizadoEn,
  });

  factory SolicitudInsumo.fromJson(Map<String, dynamic> json) {
    return SolicitudInsumo(
      id: json['id'] as String,
      empresaId: json['empresa_id'] as String,
      sucursalId: json['sucursal_id'] as String?,
      hospitalizacionId: json['hospitalizacion_id'] as String?,
      pacienteNombre: json['paciente_nombre'] as String?,
      productoId: json['producto_id'] as String,
      productoNombre: json['producto_nombre'] as String?,
      productoUnidad: json['producto_unidad'] as String?,
      cantidad: (json['cantidad'] as num?) ?? 1,
      unidad: json['unidad'] as String?,
      motivo: json['motivo'] as String?,
      estado: json['estado'] as String? ?? 'pendiente',
      notasBodega: json['notas_bodega'] as String?,
      solicitadoPor: json['solicitado_por'] as String?,
      atendidoPor: json['atendido_por'] as String?,
      creadoEn: DateTime.parse(json['creado_en'] as String),
      actualizadoEn: DateTime.parse(json['actualizado_en'] as String),
    );
  }

  Map<String, dynamic> toInsertJson() => {
    'empresa_id': empresaId,
    if (sucursalId != null) 'sucursal_id': sucursalId,
    if (hospitalizacionId != null) 'hospitalizacion_id': hospitalizacionId,
    if (pacienteNombre != null) 'paciente_nombre': pacienteNombre,
    'producto_id': productoId,
    if (productoNombre != null) 'producto_nombre': productoNombre,
    if (productoUnidad != null) 'producto_unidad': productoUnidad,
    'cantidad': cantidad,
    if (unidad != null) 'unidad': unidad,
    if (motivo != null) 'motivo': motivo,
    'estado': estado,
    if (solicitadoPor != null) 'solicitado_por': solicitadoPor,
  };

  String get estadoLabel => switch (estado) {
    'pendiente' => 'Pendiente',
    'preparando' => 'Preparando',
    'despachado' => 'Despachado',
    'cancelado' => 'Cancelado',
    _ => estado,
  };

  String get displayNombre => productoNombre ?? productoId;
  String get displayUnidad => unidad ?? productoUnidad ?? '';
}
