/// ═════════════════════════════════════════════
/// FILE: inventory_flow_repository.dart
/// PURPOSE: Único contrato de operaciones atómicas y consultas de inventario.
/// STATUS: READY
/// NEXT PHASE: Aplicar migración 20261011_inventory_flow.sql en Supabase.
/// ═════════════════════════════════════════════
library;

import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_logger.dart';
import 'organization_repository.dart';
import '../models/inventory_qr.dart';

// ╔════════════════════════╗
// ║ REPOSITORY             ║
// ╚════════════════════════╝
class InventoryFlowRepository {
  SupabaseClient get _client => Supabase.instance.client;

  /// Keep this key and the exact payload until the server acknowledges a command.
  static String operationId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<Map<String, dynamic>> execute(
    String id,
    String action,
    Map<String, dynamic> data,
  ) async {
    if (OrganizationRepository.context.consultaOnly)
      throw StateError(OrganizationRepository.consultationNotice);
    AppLogger.log('Inventario: $action ($id)');
    final result = await _client.rpc(
      'inventario_operar',
      params: {
        'p_id': id,
        'p_accion': action,
        'p_datos': data,
        'p_empresa_id': OrganizationRepository.context.empresaId,
        'p_sucursal_id': OrganizationRepository.context.sucursalId,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Set<InventoryQrType>> qrTypes() async {
    if (OrganizationRepository.context.consultaOnly) {
      final data = await OrganizationRepository().qrCatalog();
      return InventoryQrType.values
          .where((t) => (data['qr_tipos'] as List).contains(t.key))
          .toSet();
    }
    final row = await _client
        .from('empresa')
        .select('qr_tipos')
        .eq('id', OrganizationRepository.context.empresaId)
        .single();
    return InventoryQrType.values
        .where((t) => (row['qr_tipos'] as List).contains(t.key))
        .toSet();
  }

  Future<Map<String, dynamic>> resolveQr(
    InventoryQr qr, {
    bool generate = false,
  }) async {
    final ctx = OrganizationRepository.context;
    final result = await _client.rpc(
      'consultar_qr',
      params: {
        'p_empresa_id': ctx.empresaId,
        'p_sucursal_id': ctx.sucursalId,
        'p_tipo': qr.type.key,
        'p_id': qr.id,
        'p_generar': generate,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<List<Map<String, dynamic>>> auditForOperation(String id) async {
    final rows = await _client
        .from('audit_logs')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .eq('operacion_id', id)
        .order('id_audit');
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<void> updateLotMetadata(
    String lotId, {
    required String numeroLote,
    String? fechaVencimiento,
    String? condicionesAlmacenamiento,
  }) async {
    if (OrganizationRepository.context.consultaOnly)
      throw StateError(OrganizationRepository.consultationNotice);
    await _client
        .from('lotes')
        .update({
          'numero_lote': numeroLote,
          'fecha_vencimiento': fechaVencimiento,
          if (condicionesAlmacenamiento != null)
            'condiciones_almacenamiento': condicionesAlmacenamiento,
        })
        .eq('id', lotId)
        .eq('empresa_id', OrganizationRepository.context.empresaId);
  }

  Future<List<Map<String, dynamic>>> rows(String table) async {
    if (OrganizationRepository.context.consultaOnly)
      throw StateError(OrganizationRepository.consultationNotice);
    // Explicit read allowlist, no arbitrary relation names from UI input.
    if (!const {
      'stock_inventario',
      'recepciones',
      'recepcion_lineas',
      'traslados',
      'traslado_lineas',
      'movimientos_inventario',
      'reposicion_inventario',
      'pedidos_inventario',
    }.contains(table)) {
      throw ArgumentError.value(table, 'table');
    }
    final empresaId = OrganizationRepository.context.empresaId;
    final products = await _client
        .from('inventario')
        .select('id')
        .eq('empresa_id', empresaId);
    final productIds = products.map((p) => p['id'] as String).toList();
    if ((table == 'stock_inventario' || table == 'reposicion_inventario') &&
        productIds.isEmpty)
      return [];
    final rows = <Map<String, dynamic>>[];
    final key = table == 'reposicion_inventario' ? 'producto_id' : 'id';
    const pageSize = 500;
    for (var offset = 0; ; offset += pageSize) {
      final query = _client.from(table).select();
      final scoped =
          table == 'stock_inventario' || table == 'reposicion_inventario'
          ? query.inFilter('producto_id', productIds)
          : query.eq('empresa_id', empresaId);
      final page = await scoped.order(key).range(offset, offset + pageSize - 1);
      rows.addAll(page.map((r) => Map<String, dynamic>.from(r)));
      if (page.length < pageSize) return rows;
    }
  }
}
