/// ═════════════════════════════════════════════
/// FILE: supabase_service.dart
/// PURPOSE: Operaciones reales de base de datos contra Supabase (esquema clínico cloud)
/// STATUS: READY
/// NEXT PHASE: contactos_emergencia, consulta_sintomas y archivos_consulta en Fase 2
/// ═════════════════════════════════════════════

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment_model.dart';
import '../models/consulta_model.dart';
import '../models/patient_model.dart';
import '../utils/app_logger.dart';

// ╔════════════════════════╗
// ║ SERVICES / DATABASE    ║
// ╚════════════════════════╝

/// Servicio de base de datos real contra las tablas clínicas de Supabase:
/// `pacientes`, `citas` y `consultas`.
class SupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  // ─────────────────────────────────────────
  // PACIENTES
  // ─────────────────────────────────────────
  Future<List<Patient>> getPatients() async {
    AppLogger.log('SUPABASE_SERVICE.getPatients() → tabla pacientes');
    final rows = await _client.from('pacientes').select().order('nombre');
    return rows.map(Patient.fromJson).toList();
  }

  Future<Patient> insertPatient(Patient patient) async {
    AppLogger.log('SUPABASE_SERVICE.insertPatient(${patient.numeroExpediente})');
    final payload = patient.toJson()..remove('id');
    final rows = await _client.from('pacientes').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo crear el paciente');
    }
    return Patient.fromJson(rows.first);
  }

  Future<void> updatePatient(Patient patient) async {
    AppLogger.log('SUPABASE_SERVICE.updatePatient(${patient.id})');
    await _client
        .from('pacientes')
        .update(patient.toJson())
        .eq('id', patient.id);
  }

  Future<void> deletePatient(String patientId) async {
    AppLogger.log('SUPABASE_SERVICE.deletePatient($patientId)');
    await _client.from('pacientes').delete().eq('id', patientId);
  }

  // ─────────────────────────────────────────
  // CITAS
  // ─────────────────────────────────────────
  Future<List<Appointment>> getAppointments() async {
    AppLogger.log('SUPABASE_SERVICE.getAppointments() → tabla citas');
    final rows = await _client.from('citas').select().order('fecha');
    return rows.map(Appointment.fromJson).toList();
  }

  Future<List<Appointment>> getAppointmentsByPatient(String patientId) async {
    AppLogger.log('SUPABASE_SERVICE.getAppointmentsByPatient($patientId)');
    final rows = await _client
        .from('citas')
        .select()
        .eq('paciente_id', patientId)
        .order('fecha');
    return rows.map(Appointment.fromJson).toList();
  }

  Future<Appointment> insertAppointment(Appointment appointment) async {
    AppLogger.log('SUPABASE_SERVICE.insertAppointment(${appointment.patientId})');
    final payload = appointment.toJson()..remove('id');
    final rows =
        await _client.from('citas').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo crear la cita');
    }
    return Appointment.fromJson(rows.first);
  }

  // ─────────────────────────────────────────
  // CONSULTAS
  // ─────────────────────────────────────────
  Future<List<Consulta>> getConsultas(String patientId) async {
    AppLogger.log('SUPABASE_SERVICE.getConsultas($patientId) → tabla consultas');
    final rows = await _client
        .from('consultas')
        .select()
        .eq('paciente_id', patientId)
        .order('fecha_consulta', ascending: false);
    return rows.map(Consulta.fromJson).toList();
  }

  Future<Consulta> insertConsulta(Consulta consulta) async {
    AppLogger.log('SUPABASE_SERVICE.insertConsulta(${consulta.pacienteId})');
    final payload = consulta.toJson()..remove('id');
    final rows =
        await _client.from('consultas').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo registrar la consulta');
    }
    return Consulta.fromJson(rows.first);
  }

  Future<void> updateConsulta(Consulta consulta) async {
    AppLogger.log('SUPABASE_SERVICE.updateConsulta(${consulta.id})');
    await _client
        .from('consultas')
        .update(consulta.toJson())
        .eq('id', consulta.id);
  }

  Future<void> deleteConsulta(String consultaId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteConsulta($consultaId)');
    await _client.from('consultas').delete().eq('id', consultaId);
  }
}