/// ═════════════════════════════════════════════
/// FILE: supabase_service.dart
/// PURPOSE: Operaciones reales de base de datos contra Supabase (esquema clínico + warehouse)
/// STATUS: READY
/// NEXT PHASE: contactos_emergencia, consulta_sintomas y archivos_consulta en Fase 2
/// ═════════════════════════════════════════════

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment_model.dart';
import '../models/audit_log_model.dart';
import '../models/consulta_model.dart';
import '../models/inventory_item_model.dart';
import '../models/patient_model.dart';
import '../models/product_lot_model.dart';
import '../models/shelf_model.dart';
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

  // ─────────────────────────────────────────
  // INVENTARIO
  // ─────────────────────────────────────────
  Future<List<InventoryItem>> getInventoryItems() async {
    AppLogger.log('SUPABASE_SERVICE.getInventoryItems() → tabla inventario');
    final rows = await _client.from('inventario').select().order('nombre');
    return rows.map(InventoryItem.fromJson).toList();
  }

  Future<InventoryItem> insertInventoryItem(InventoryItem item) async {
    AppLogger.log('SUPABASE_SERVICE.insertInventoryItem(${item.sku})');
    final payload = item.toJson()..remove('id');
    final rows = await _client.from('inventario').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo crear el producto de inventario');
    }
    return InventoryItem.fromJson(rows.first);
  }

  Future<void> updateInventoryItem(InventoryItem item) async {
    AppLogger.log('SUPABASE_SERVICE.updateInventoryItem(${item.id})');
    await _client
        .from('inventario')
        .update(item.toJson())
        .eq('id', item.id);
  }

  Future<void> deleteInventoryItem(String itemId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteInventoryItem($itemId)');
    await _client.from('inventario').delete().eq('id', itemId);
  }

  // ─────────────────────────────────────────
  // ESTANTERIAS
  // ─────────────────────────────────────────
  Future<List<Shelf>> getShelves() async {
    AppLogger.log('SUPABASE_SERVICE.getShelves() → tabla estanterias');
    final rows = await _client.from('estanterias').select().order('codigo');
    return rows.map(Shelf.fromJson).toList();
  }

  Future<Shelf> insertShelf(Shelf shelf) async {
    AppLogger.log('SUPABASE_SERVICE.insertShelf(${shelf.codigo})');
    final payload = shelf.toJson()..remove('id');
    final rows = await _client.from('estanterias').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo crear la estantería');
    }
    return Shelf.fromJson(rows.first);
  }

  Future<void> updateShelf(Shelf shelf) async {
    AppLogger.log('SUPABASE_SERVICE.updateShelf(${shelf.id})');
    await _client.from('estanterias').update(shelf.toJson()).eq('id', shelf.id);
  }

  Future<void> deleteShelf(String shelfId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteShelf($shelfId)');
    await _client.from('estanterias').delete().eq('id', shelfId);
  }

  // ─────────────────────────────────────────
  // LOTES
  // ─────────────────────────────────────────
  Future<List<ProductLot>> getLots() async {
    AppLogger.log('SUPABASE_SERVICE.getLots() → tabla lotes');
    final rows = await _client
        .from('lotes')
        .select()
        .order('fecha_ingreso', ascending: false);
    return rows.map(ProductLot.fromJson).toList();
  }

  Future<ProductLot> insertLot(ProductLot lot) async {
    AppLogger.log('SUPABASE_SERVICE.insertLot(${lot.numeroLote})');
    final payload = lot.toJson()..remove('id');
    final rows = await _client.from('lotes').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo registrar el lote');
    }
    return ProductLot.fromJson(rows.first);
  }

  Future<void> updateLot(ProductLot lot) async {
    AppLogger.log('SUPABASE_SERVICE.updateLot(${lot.id})');
    await _client.from('lotes').update(lot.toJson()).eq('id', lot.id);
  }

  Future<void> deleteLot(String lotId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteLot($lotId)');
    await _client.from('lotes').delete().eq('id', lotId);
  }

  // ─────────────────────────────────────────
  // AUDITORÍA
  // ─────────────────────────────────────────
  Future<void> insertAuditLog(AuditLog auditLog) async {
    AppLogger.log('SUPABASE_SERVICE.insertAuditLog(${auditLog.accion} → ${auditLog.entidad})');
    await _client.from('audit_logs').insert(auditLog.toJson());
  }
}
