library;

import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/solicitud_insumo_model.dart';
import 'organization_repository.dart';

class SolicitudInsumoRepository {
  SupabaseClient get _db => Supabase.instance.client;

  static const _table = 'solicitudes_insumos';

  Future<SolicitudInsumo> create(SolicitudInsumo solicitud) async {
    final row = await _db
        .from(_table)
        .insert(solicitud.toInsertJson())
        .select()
        .single();
    return SolicitudInsumo.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> updateEstado(
    String id,
    String estado, {
    String? notasBodega,
    String? atendidoPor,
  }) async {
    await _db.from(_table).update({
      'estado': estado,
      'actualizado_en': DateTime.now().toUtc().toIso8601String(),
      if (notasBodega != null) 'notas_bodega': notasBodega,
      if (atendidoPor != null) 'atendido_por': atendidoPor,
    }).eq('id', id);
  }

  /// Real-time stream de TODAS las solicitudes de la empresa (para bodega).
  Stream<List<SolicitudInsumo>> streamByEmpresa(String empresaId) {
    return _db
        .from(_table)
        .stream(primaryKey: ['id'])
        .eq('empresa_id', empresaId)
        .order('creado_en', ascending: false)
        .map(
          (rows) => rows
              .map((r) => SolicitudInsumo.fromJson(Map<String, dynamic>.from(r)))
              .toList(),
        );
  }

  /// Real-time stream de las solicitudes del doctor (para clínica).
  Stream<List<SolicitudInsumo>> streamByUser(String userId) {
    return _db
        .from(_table)
        .stream(primaryKey: ['id'])
        .eq('solicitado_por', userId)
        .order('creado_en', ascending: false)
        .map(
          (rows) => rows
              .map((r) => SolicitudInsumo.fromJson(Map<String, dynamic>.from(r)))
              .toList(),
        );
  }

  /// Lotes con stock disponible para el producto dado.
  Future<List<Map<String, dynamic>>> lotesDisponibles(
    String productoId,
    String empresaId,
  ) async {
    final rows = await _db
        .from('lotes')
        .select()
        .eq('id_producto', productoId)
        .eq('empresa_id', empresaId)
        .gt('cantidad', 0)
        .order('fecha_vencimiento', ascending: true);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Registra el despacho: llama warehouse_simple 'salida' y marca despachado.
  Future<void> despachar(
    SolicitudInsumo solicitud,
    String loteId, {
    String? notasBodega,
  }) async {
    final ctx = OrganizationRepository.context;
    final userId = _db.auth.currentUser?.id;
    final motivo =
        'Solicitud clínica: ${solicitud.motivo ?? solicitud.productoNombre ?? solicitud.productoId}';

    await _db.rpc('warehouse_simple', params: {
      'p_empresa_id': ctx.empresaId,
      'p_sucursal_id': ctx.sucursalId,
      'p_accion': 'salida',
      'p_datos': {
        'lote_id': loteId,
        'cantidad': solicitud.cantidad,
        'fecha': DateTime.now().toUtc().toIso8601String(),
        'motivo': motivo,
      },
      'p_id': _operationId(),
    });

    await updateEstado(
      solicitud.id,
      'despachado',
      notasBodega: notasBodega,
      atendidoPor: userId,
    );
  }

  static String _operationId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  /// Productos más solicitados en los últimos 30 días (para tracking de demanda).
  Future<List<Map<String, dynamic>>> topSolicitados(String empresaId) async {
    final rows = await _db
        .from(_table)
        .select('producto_id, producto_nombre')
        .eq('empresa_id', empresaId)
        .gte(
          'creado_en',
          DateTime.now().subtract(const Duration(days: 30)).toUtc().toIso8601String(),
        )
        .neq('estado', 'cancelado');
    final counts = <String, int>{};
    final names = <String, String>{};
    for (final r in rows) {
      final id = r['producto_id'] as String;
      counts[id] = (counts[id] ?? 0) + 1;
      names[id] = r['producto_nombre'] as String? ?? id;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries
        .take(10)
        .map((e) => {'producto_id': e.key, 'nombre': names[e.key], 'solicitudes': e.value})
        .toList();
  }
}
