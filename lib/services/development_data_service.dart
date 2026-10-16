import '../models/appointment_model.dart';
import '../models/consulta_model.dart';
import '../models/contacto_emergencia_model.dart';
import '../models/especialidad_model.dart';
import '../models/inventory_item_model.dart';
import '../models/inventory_qr.dart';
import '../models/patient_model.dart';
import '../models/product_lot_model.dart';
import '../models/shelf_model.dart';
import '../repositories/inventory_flow_repository.dart';
import 'supabase_service.dart';

/// Empty development views reuse the real screens without reading or changing data.
/// Unimplemented operations fail locally, rather than falling through to Supabase.
class DevelopmentDataService implements SupabaseService {
  @override
  Future<List<Patient>> getPatients() async => [];
  @override
  Future<Patient?> findPatientByDpiOrExpediente(String query) async => null;
  @override
  Future<ContactoEmergencia?> getContactoEmergencia(String pacienteId) async =>
      null;
  @override
  Future<List<Especialidad>> getEspecialidades() async => [];
  @override
  Future<List<Appointment>> getAppointments() async => [];
  @override
  Future<List<Appointment>> getAppointmentsByPatient(String patientId) async =>
      [];
  @override
  Future<List<Consulta>> getConsultas(String patientId) async => [];
  @override
  Future<List<Consulta>> getConsultasByEspecialidad(
    String especialidadId,
  ) async => [];
  @override
  Future<List<InventoryItem>> getInventoryItems() async => [];
  @override
  Future<List<ProductLot>> getLots() async => [];
  @override
  Future<List<Shelf>> getShelves() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Acceso de desarrollo para visualizar. Inicia sesión y selecciona tu organización para guardar datos.',
  );
}

class DevelopmentInventoryRepository implements InventoryFlowRepository {
  @override
  Future<List<Map<String, dynamic>>> rows(String table) async => [];
  @override
  Future<Set<InventoryQrType>> qrTypes() async =>
      InventoryQrType.values.toSet();
  @override
  Future<List<Map<String, dynamic>>> auditForOperation(String id) async => [];
  @override
  Future<Map<String, dynamic>> resolveQr(
    InventoryQr qr, {
    bool generate = false,
  }) async => throw const FormatException(
    'Inicia sesión para consultar una etiqueta de inventario persistida.',
  );
  @override
  Future<Map<String, dynamic>> execute(
    String id,
    String action,
    Map<String, dynamic> data,
  ) async => throw StateError(
    'Acceso de desarrollo para visualizar. Inicia sesión y selecciona tu organización para guardar datos.',
  );
}
