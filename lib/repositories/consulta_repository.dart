/// ═════════════════════════════════════════════
/// FILE: consulta_repository.dart
/// PURPOSE: Abstracción de repositorio para consultas clínicas (tabla public.consultas)
/// STATUS: READY
/// NEXT PHASE: Vinculación con recetas de medicamentos e inventario
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/consulta_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para el registro y consulta de atenciones médicas reales.
class ConsultaRepository {
  final SupabaseService _supabaseService;

  ConsultaRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Consulta>> getConsultas(String patientId) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.getConsultas($patientId)');
    return await _supabaseService.getConsultas(patientId);
  }

  Future<List<Consulta>> getConsultasByEspecialidad(String especialidadId) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.getConsultasByEspecialidad($especialidadId)');
    return await _supabaseService.getConsultasByEspecialidad(especialidadId);
  }

  Future<Consulta> addConsulta(Consulta consulta, {String? citaOrigenId}) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.addConsulta(${consulta.pacienteId}, citaOrigenId: $citaOrigenId)');
    return await _supabaseService.insertConsulta(consulta, citaOrigenId: citaOrigenId);
  }

  Future<void> updateConsulta(Consulta consulta) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.updateConsulta(${consulta.id})');
    await _supabaseService.updateConsulta(consulta);
  }

  Future<void> deleteConsulta(String consultaId) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.deleteConsulta($consultaId)');
    await _supabaseService.deleteConsulta(consultaId);
  }
}