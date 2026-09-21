/// ═════════════════════════════════════════════
/// FILE: especialidad_repository.dart
/// PURPOSE: Repositorio para la gestión y consulta de especialidades médicas
/// STATUS: READY
/// NEXT PHASE: Caché local de especialidades en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/especialidad_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para el catálogo de especialidades médicas (tabla public.especialidades).
class EspecialidadRepository {
  final SupabaseService _supabaseService;

  EspecialidadRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Especialidad>> getEspecialidades() async {
    debugPrint('[STOCKMIND] [ESPECIALIDAD_REPOSITORY] Repository.getEspecialidades()');
    return await _supabaseService.getEspecialidades();
  }

  Future<Especialidad> createEspecialidad({
    required String nombre,
    bool esEmergencia = false,
  }) async {
    debugPrint('[STOCKMIND] [ESPECIALIDAD_REPOSITORY] Repository.createEspecialidad($nombre)');
    return await _supabaseService.insertEspecialidad(
      nombre: nombre,
      esEmergencia: esEmergencia,
    );
  }

  Future<Especialidad> updateEspecialidad(Especialidad especialidad) async {
    debugPrint('[STOCKMIND] [ESPECIALIDAD_REPOSITORY] Repository.updateEspecialidad(${especialidad.id})');
    return await _supabaseService.updateEspecialidad(especialidad);
  }

  Future<void> deleteEspecialidad(String id) async {
    debugPrint('[STOCKMIND] [ESPECIALIDAD_REPOSITORY] Repository.deleteEspecialidad($id)');
    return await _supabaseService.deleteEspecialidad(id);
  }
}
