/// ═════════════════════════════════════════════
/// FILE: appointment_repository.dart
/// PURPOSE: Abstracción de repositorio para la gestión de citas médicas (tabla citas)
/// STATUS: READY
/// NEXT PHASE: Agenda del día y estados de asistencia en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import '../models/appointment_model.dart';
import '../services/supabase_service.dart';

// ╔════════════════════════╗
// ║ REPOSITORIES           ║
// ╚════════════════════════╝

/// Repositorio para la gestión de citas de pacientes.
class AppointmentRepository {
  final SupabaseService _supabaseService;

  AppointmentRepository({SupabaseService? supabaseService})
      : _supabaseService = supabaseService ?? SupabaseService();

  Future<List<Appointment>> getAppointments() async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.getAppointments() → [calling service]');
    return await _supabaseService.getAppointments();
  }

  Future<List<Appointment>> getAppointmentsByPatient(String patientId) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.getAppointmentsByPatient($patientId)');
    return await _supabaseService.getAppointmentsByPatient(patientId);
  }

  Future<Appointment> addAppointment(Appointment appointment) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.addAppointment(${appointment.patientId}) → [calling service]');
    return await _supabaseService.insertAppointment(appointment);
  }
}