/// FILE: organization_repository.dart
/// PURPOSE: Contexto autorizado y operaciones transaccionales de organización.
/// STATUS: READY
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OrganizationContext {
  final String empresaId, sucursalId, tipo, rol;
  final bool administrador;
  const OrganizationContext({
    required this.empresaId,
    required this.sucursalId,
    required this.tipo,
    required this.rol,
    required this.administrador,
  });
  bool get salud =>
      const ['hospital', 'clinica', 'sanatorio', 'laboratorio'].contains(tipo);
  bool get medico => salud && rol == 'medico';
}

final organizationContextProvider = StateProvider<OrganizationContext?>(
  (ref) => null,
);

class OrganizationRepository {
  static OrganizationContext? current;
  static String? registrationDoctor;
  SupabaseClient get client => Supabase.instance.client;
  static OrganizationContext get context =>
      current ?? (throw StateError('Seleccione empresa y sucursal'));
  Future<Map<String, dynamic>> operate(
    String action,
    Map<String, dynamic> data,
  ) async {
    final result = await client.rpc(
      'organizacion_operar',
      params: {'p_accion': action, 'p_datos': data},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<List<Map<String, dynamic>>> rows(
    String table, {
    String? empresaId,
  }) async {
    final query = client.from(table).select();
    final rows = empresaId == null
        ? await query
        : await query.eq('empresa_id', empresaId);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }
}
