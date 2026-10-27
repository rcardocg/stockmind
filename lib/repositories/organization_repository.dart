/// FILE: organization_repository.dart
/// PURPOSE: Contexto autorizado y operaciones transaccionales de organización.
/// STATUS: READY
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OrganizationContext {
  final String empresaId, sucursalId, tipo, rol;
  final bool administrador;
  final bool consultaOnly;
  final bool clinicaDisponible;
  final String? empresaNombre, sucursalNombre;
  const OrganizationContext({
    required this.empresaId,
    required this.sucursalId,
    required this.tipo,
    required this.rol,
    required this.administrador,
    this.consultaOnly = false,
    this.clinicaDisponible = true,
    this.empresaNombre,
    this.sucursalNombre,
  });
  bool get salud =>
      const ['hospital', 'clinica', 'sanatorio', 'laboratorio'].contains(tipo);
  bool get medico => salud && rol == 'medico';
  bool get agenda =>
      salud && (rol == 'secretaria' || rol == 'administrador_sucursal');
  String get nombreRol => administrador
      ? medico
            ? 'Administrador de empresa · Doctor'
            : 'Administrador de empresa'
      : switch (rol) {
          'medico' => 'Doctor',
          'secretaria' => 'Asistente / secretaría',
          'administrador_sucursal' => 'Administrador de clínica',
          'inventario' => 'Inventario',
          'lector' => 'Consulta / lector',
          _ => rol,
        };
  bool get warehouse => rol == 'inventario' || (consultaOnly && administrador);
}

final organizationContextProvider = StateProvider<OrganizationContext?>(
  (ref) => null,
);

class OrganizationRepository {
  static const consultationNotice =
      'La base actual permite consultar catálogo, lotes y ubicaciones. '
      'No almacena cantidades: ingresos, retiros y traslados de existencias quedan pendientes.';

  Future<Map<String, dynamic>?> loadOrganization() async {
    try {
      final profile = await client.rpc('perfil_usuario');
      return Map<String, dynamic>.from(profile as Map);
    } on PostgrestException catch (error) {
      if (error.code != 'PGRST202') rethrow;
    }
    try {
      final data = await operate('consultar', {});
      return data['solo_consulta'] == true ? data : null;
    } on PostgrestException catch (e) {
      // Compatibility with the existing full backend, which predates this read action.
      if (e.code == 'P0001' && e.message == 'Operación desconocida')
        return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> qrCatalog() => operate('catalogo_qr', {
    'empresa_id': context.empresaId,
    'sucursal_id': context.sucursalId,
  });

  static String describeError(Object error) {
    if (error is PostgrestException) {
      if (error.code == 'PGRST202') {
        return 'El servidor no encuentra la operación requerida (${error.code}). '
            'Debe comprobarse la migración y la firma de la función en Supabase. '
            'Esta solicitud no ejecutó la operación.';
      }
      if (error.code == 'PGRST205') {
        return 'El servidor no encuentra una tabla requerida (${error.code}). '
            'Debe comprobarse la migración y el esquema public en Supabase.';
      }
      return '${error.message} (${error.code ?? 'base de datos'})';
    }
    return '$error';
  }

  static OrganizationContext? current;
  static String? registrationDoctor;
  SupabaseClient get client => Supabase.instance.client;
  static OrganizationContext get context =>
      current ?? (throw StateError('Seleccione empresa y sucursal'));

  Future<void> registerCurrentUserAsDoctor({
    required String empresaId,
    required String sucursalId,
    required List<String> especialidades,
  }) async {
    final user = client.auth.currentUser;
    if (user == null || user.emailConfirmedAt == null) {
      throw StateError('Inicie sesión con correo confirmado');
    }
    if (especialidades.isEmpty) {
      throw StateError('Seleccione al menos una especialidad');
    }
    // The existing RPC verifies company administration on the server.
    await client.rpc(
      'asignar_personal_directo',
      params: {
        'p_empresa_id': empresaId,
        'p_usuario_id': user.id,
        'p_rol_empresa': 'administrador',
        'p_asignaciones': [
          {
            'sucursal_id': sucursalId,
            'rol': 'medico',
            'especialidades': especialidades,
          },
        ],
      },
    );
  }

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
