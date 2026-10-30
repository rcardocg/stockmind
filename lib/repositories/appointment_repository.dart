/// ═════════════════════════════════════════════
/// FILE: appointment_repository.dart
/// PURPOSE: Abstracción de repositorio para la gestión de citas médicas (tabla public.citas)
/// STATUS: READY
/// NEXT PHASE: Vinculación con agenda médica por especialista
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

  Future<Map<String, dynamic>> getReferralDirectory() =>
      _supabaseService.getReferralDirectory();

  Future<Map<String, dynamic>> getReceiverOccupation({
    required String clinicId,
    required String specialtyId,
    required String doctorId,
    required String date,
  }) => _supabaseService.getReceiverOccupation(
    clinicId: clinicId,
    specialtyId: specialtyId,
    doctorId: doctorId,
    date: date,
  );

  Future<List<Appointment>> getAppointments() async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.getAppointments()');
    return await _supabaseService.getAppointments();
  }

  Future<List<Appointment>> getAppointmentsByPatient(String patientId) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.getAppointmentsByPatient($patientId)');
    return await _supabaseService.getAppointmentsByPatient(patientId);
  }

  Future<Appointment> addAppointment(Appointment appointment) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.addAppointment(${appointment.patientId})');
    return await _supabaseService.insertAppointment(appointment);
  }

  Future<void> updateEstado(
    String appointmentId,
    String nuevoEstado, {
    String? consultaId,
    String? descripcionAudit,
  }) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.updateEstado($appointmentId -> $nuevoEstado)');
    await _supabaseService.updateAppointmentEstado(
      appointmentId,
      nuevoEstado,
      consultaId: consultaId,
      descripcionAudit: descripcionAudit,
    );
  }

  Future<void> deleteAppointment(String appointmentId) async {
    debugPrint('[STOCKMIND] [APPOINTMENT_REPOSITORY] Repository.deleteAppointment($appointmentId)');
    await _supabaseService.deleteAppointment(appointmentId);
  }
}