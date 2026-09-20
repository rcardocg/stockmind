/// ═════════════════════════════════════════════
/// FILE: patient_repository.dart
/// PURPOSE: Abstracción de repositorio para gestión de pacientes clínicos (tabla public.pacientes)
/// STATUS: READY
/// NEXT PHASE: Búsqueda avanzada y antecedentes clínicos en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/contacto_emergencia_model.dart';
import '../models/patient_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión clínica de pacientes y contactos de emergencia.
class PatientRepository {
  final SupabaseService _supabaseService;

  PatientRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Patient>> getPatients() async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.getPatients()');
    return await _supabaseService.getPatients();
  }

  Future<Patient?> findPatientByDpiOrExpediente(String query) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.findPatientByDpiOrExpediente($query)');
    return await _supabaseService.findPatientByDpiOrExpediente(query);
  }

  Future<ContactoEmergencia?> getContactoEmergencia(String pacienteId) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.getContactoEmergencia($pacienteId)');
    return await _supabaseService.getContactoEmergencia(pacienteId);
  }

  Future<void> saveContactoEmergencia(ContactoEmergencia contacto) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.saveContactoEmergencia(${contacto.pacienteId})');
    await _supabaseService.saveContactoEmergencia(contacto);
  }

  Future<Patient> addPatient(Patient patient) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.addPatient(${patient.nombre})');
    return await _supabaseService.insertPatient(patient);
  }

  Future<void> updatePatient(Patient patient) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.updatePatient(${patient.id})');
    await _supabaseService.updatePatient(patient);
  }

  Future<void> deletePatient(String patientId) async {
    debugPrint('[STOCKMIND] [PATIENT_REPOSITORY] Repository.deletePatient($patientId)');
    await _supabaseService.deletePatient(patientId);
  }
}