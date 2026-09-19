/// ═════════════════════════════════════════════
/// FILE: audit_log_model.dart
/// PURPOSE: Modelo de datos para registros de auditoría (tabla public.audit_logs)
/// STATUS: READY
/// NEXT PHASE: Registrar operaciones de warehouse en auditoría automáticamente en Fase 2
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

/// Trazabilidad de acciones realizadas sobre las entidades del sistema.
class AuditLog {
  final int? idAudit;

  /// Id del usuario que ejecutó la acción (public.users). Nulo si no aplica.
  final int? userId;
  final DateTime createdAt;

  /// Tipo de acción (ej. "INSERT", "UPDATE", "DELETE").
  final String accion;

  /// Entidad afectada (ej. "inventario", "lotes", "estanterias").
  final String entidad;
  final String? entidadId;

  /// Estado previo de la entidad en formato JSON (puede ser nulo).
  final Map<String, dynamic>? valorAnterior;

  /// Estado posterior de la entidad en formato JSON.
  final Map<String, dynamic>? valorNuevo;
  final String? descripcion;

  AuditLog({
    this.idAudit,
    this.userId,
    required this.createdAt,
    required this.accion,
    required this.entidad,
    this.entidadId,
    this.valorAnterior,
    this.valorNuevo,
    this.descripcion,
  }) {
    assert(accion.isNotEmpty, 'La acción es obligatoria');
    assert(entidad.isNotEmpty, 'La entidad es obligatoria');
  }

  factory AuditLog.fromJson(Map<String, dynamic> json) {
    return AuditLog(
      idAudit: json['id_audit'] as int?,
      userId: json['user_id'] as int?,
      createdAt: DateTime.tryParse(json['created_at'] as String) ??
          DateTime.now(),
      accion: json['accion'] as String? ?? '',
      entidad: json['entidad'] as String? ?? '',
      entidadId: json['entidad_id'] as String?,
      valorAnterior: json['valor_anterior'] as Map<String, dynamic>?,
      valorNuevo: json['valor_nuevo'] as Map<String, dynamic>?,
      descripcion: json['descripcion'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'accion': accion,
      'entidad': entidad,
      'entidad_id': entidadId,
      'valor_anterior': valorAnterior,
      'valor_nuevo': valorNuevo,
      'descripcion': descripcion,
    };
  }
}
