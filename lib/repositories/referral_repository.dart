import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/development_provider.dart';
import 'organization_repository.dart';

/// All access and transitions are authorized by the server, including context.
class ReferralRepository {
  Map<String, dynamic> _context() {
    final context = OrganizationRepository.context;
    return {
      'p_empresa_id': context.empresaId,
      'p_sucursal_id': context.sucursalId,
    };
  }

  Future<List<Map<String, dynamic>>> inbox() async {
    final data = await Supabase.instance.client.rpc(
      'referencias_medico',
      params: _context(),
    );
    return (data as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  Future<Map<String, dynamic>> respond(
    String consultationId,
    bool accept, {
    String? date,
    String? time,
  }) async {
    final result = await Supabase.instance.client.rpc(
      'responder_referencia',
      params: {
        ..._context(),
        'p_consulta_id': consultationId,
        'p_aceptar': accept,
        'p_fecha': ?date,
        'p_hora': ?time,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> occupation(
    String consultationId,
    String date,
  ) async {
    final result = await Supabase.instance.client.rpc(
      'ocupacion_traspaso',
      params: {..._context(), 'p_consulta_id': consultationId, 'p_fecha': date},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>?> contextForAppointment(
    String appointmentId,
  ) async {
    final data = await Supabase.instance.client.rpc(
      'contexto_cita_traspaso',
      params: {..._context(), 'p_cita_id': appointmentId},
    );
    return data == null ? null : Map<String, dynamic>.from(data as Map);
  }

  Future<void> cancel(String consultationId) async {
    await Supabase.instance.client.rpc(
      'cancelar_traspaso',
      params: {..._context(), 'p_consulta_id': consultationId},
    );
  }

  Future<Map<String, dynamic>> record(String patientId) async {
    final data = await Supabase.instance.client.rpc(
      'expediente_referido',
      params: {..._context(), 'p_paciente_id': patientId},
    );
    return Map<String, dynamic>.from(data as Map);
  }
}

final referralRepositoryProvider = Provider((ref) => ReferralRepository());
final referralsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      final context = ref.watch(organizationContextProvider);
      if (ref.watch(developmentRoleProvider) != null ||
          (context?.medico != true && context?.agenda != true) ||
          context?.clinicaDisponible != true) {
        return [];
      }
      return ref.watch(referralRepositoryProvider).inbox();
    });
final referredRecordProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, patientId) {
      final context = ref.watch(organizationContextProvider);
      if (ref.watch(developmentRoleProvider) != null ||
          (context?.medico != true && context?.agenda != true) ||
          context?.clinicaDisponible != true) {
        throw StateError(
          'Inicie sesión como médico o asistente en una clínica autorizada.',
        );
      }
      return ref.watch(referralRepositoryProvider).record(patientId);
    });
