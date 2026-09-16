/// ═════════════════════════════════════════════
/// FILE: consulta_repository.dart
/// PURPOSE: Abstracción de repositorio para consultas clínicas (tabla consultas)
/// STATUS: READY
/// NEXT PHASE: consulta_sintomas y archivos_consulta asociados en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/consulta_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para el registro y consulta de controles obstétricos.
class ConsultaRepository {
  final SupabaseService _supabaseService;

  ConsultaRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Consulta>> getConsultas(String patientId) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.getConsultas($patientId) → [calling service]');
    return await _supabaseService.getConsultas(patientId);
  }

  Future<Consulta> addConsulta(Consulta consulta) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.addConsulta(${consulta.pacienteId}) → [calling service]');
    return await _supabaseService.insertConsulta(consulta);
  }

  Future<void> updateConsulta(Consulta consulta) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.updateConsulta(${consulta.id}) → [calling service]');
    await _supabaseService.updateConsulta(consulta);
  }

  Future<void> deleteConsulta(String consultaId) async {
    debugPrint('[STOCKMIND] [CONSULTA_REPOSITORY] Repository.deleteConsulta($consultaId) → [calling service]');
    await _supabaseService.deleteConsulta(consultaId);
  }
}