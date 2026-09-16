/// ═════════════════════════════════════════════
/// FILE: patient_repository.dart
/// PURPOSE: Abstracción de repositorio para gestión de pacientes clínicos (tabla pacientes)
/// STATUS: READY
/// NEXT PHASE: Consultas y contactos de emergencia por paciente en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/patient_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión clínica de pacientes.
class PatientRepository {
  final SupabaseService _supabaseService;

  PatientRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Patient>> getPatients() async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.getPatients() → [calling service]');
    return await _supabaseService.getPatients();
  }

  Future<Patient> addPatient(Patient patient) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.addPatient(${patient.nombre}) → [calling service]');
    return await _supabaseService.insertPatient(patient);
  }

  Future<void> updatePatient(Patient patient) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.updatePatient(${patient.id}) → [calling service]');
    await _supabaseService.updatePatient(patient);
  }

  Future<void> deletePatient(String patientId) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.deletePatient($patientId) → [calling service]');
    await _supabaseService.deletePatient(patientId);
  }
}