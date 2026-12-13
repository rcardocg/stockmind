/// ═════════════════════════════════════════════
/// FILE: supabase_service.dart
/// PURPOSE: Operaciones reales de base de datos contra Supabase (esquema clínico + warehouse)
/// STATUS: READY
/// NEXT PHASE: Vinculación con movimientos automáticos de inventario e insumos clínicos
/// ═════════════════════════════════════════════

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment_model.dart';
import '../models/audit_log_model.dart';
import '../models/consulta_model.dart';
import '../models/contacto_emergencia_model.dart';
import '../models/especialidad_model.dart';
import '../models/inventory_item_model.dart';
import '../models/patient_model.dart';
import '../models/product_lot_model.dart';
import '../models/shelf_compartment_model.dart';
import '../models/shelf_model.dart';
import '../utils/app_logger.dart';
import '../repositories/inventory_flow_repository.dart';
import '../repositories/organization_repository.dart';

// ╔════════════════════════╗
// ║ SERVICES / DATABASE    ║
// ╚════════════════════════╝

/// Servicio de base de datos real contra las tablas de Supabase:
/// `pacientes`, `contactos_emergencia`, `especialidades`, `citas`, `consultas`, `audit_logs`.
class SupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  // ─────────────────────────────────────────
  // PACIENTES
  // ─────────────────────────────────────────
  Future<List<Patient>> getPatients() async {
    AppLogger.log('SUPABASE_SERVICE.getPatients() → tabla pacientes');
    final ctx = OrganizationRepository.context;
    if (ctx.consultaOnly) {
      if (!ctx.medico) {
        // Secretaría / administrador: ve todos los pacientes de la sucursal
        final rows = await _client
            .from('pacientes')
            .select()
            .eq('empresa_id', ctx.empresaId)
            .eq('sucursal_id', ctx.sucursalId)
            .eq('is_active', true)
            .order('nombre');
        return rows.map(Patient.fromJson).toList();
      }
      // Doctor: pacientes asignados directamente
      final userId = _client.auth.currentUser!.id;
      final directRows = await _client
          .from('pacientes')
          .select('id')
          .eq('empresa_id', ctx.empresaId)
          .eq('sucursal_id', ctx.sucursalId)
          .eq('medico_usuario_id', userId)
          .eq('is_active', true);
      final ids = directRows.map<String>((r) => r['id'] as String).toSet();

      // Pacientes referidos via paciente_medicos (tabla opcional; si no existe se ignora)
      try {
        final referred = await _client
            .from('paciente_medicos')
            .select('paciente_id')
            .eq('empresa_id', ctx.empresaId)
            .eq('medico_usuario_id', userId)
            .eq('is_active', true);
        ids.addAll(referred.map<String>((r) => r['paciente_id'] as String));
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST205') rethrow;
      }

      if (ids.isEmpty) return [];
      final rows = await _client
          .from('pacientes')
          .select()
          .eq('empresa_id', ctx.empresaId)
          .inFilter('id', ids.toList())
          .eq('is_active', true)
          .order('nombre');
      return rows.map(Patient.fromJson).toList();
    }
    final assignments = await _client
        .from('paciente_medicos')
        .select('paciente_id')
        .eq('empresa_id', ctx.empresaId)
        .eq('sucursal_id', ctx.sucursalId)
        .eq('medico_usuario_id', _client.auth.currentUser!.id)
        .eq('is_active', true);
    final ids = assignments.map((a) => a['paciente_id'] as String).toList();
    if (ids.isEmpty) return [];
    final rows = await _client
        .from('pacientes')
        .select()
        .eq('empresa_id', ctx.empresaId)
        .inFilter('id', ids)
        .eq('is_active', true)
        .order('nombre');
    return rows.map(Patient.fromJson).toList();
  }

  Future<Patient?> findPatientByDpiOrExpediente(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return null;
    AppLogger.log('SUPABASE_SERVICE.findPatientByDpiOrExpediente($clean)');
    final ctx = OrganizationRepository.context;
    final scoped = _client.from('pacientes');
    // Busca por sucursal pero no limita por medico_usuario_id: un paciente referido
    // debe poder encontrarse aunque su medico_usuario_id sea otro doctor.
    final sucursalMatch = ctx.consultaOnly
        ? <String, Object>{'sucursal_id': ctx.sucursalId}
        : <String, Object>{};
    final expediente = await scoped
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .match(sucursalMatch)
        .eq('numero_expediente', clean)
        .limit(1);
    final rows = expediente.isNotEmpty
        ? expediente
        : await scoped
              .select()
              .eq('empresa_id', OrganizationRepository.context.empresaId)
              .match(sucursalMatch)
              .eq('dpi', clean)
              .limit(1);
    if (rows.isEmpty) return null;
    return Patient.fromJson(rows.first);
  }

  Future<Patient> insertPatient(Patient patient) async {
    AppLogger.log(
      'SUPABASE_SERVICE.insertPatient(${patient.numeroExpediente})',
    );
    final payload = patient.toJson()..remove('id');
    final ctx = OrganizationRepository.context;
    final data = {
      'empresa_id': ctx.empresaId,
      'sucursal_id': ctx.sucursalId,
      'medico_usuario_id':
          OrganizationRepository.registrationDoctor ??
          _client.auth.currentUser!.id,
      'paciente': payload,
    };
    final result = ctx.consultaOnly
        ? await _client.rpc('registrar_paciente', params: {'p_datos': data})
        : await OrganizationRepository().operate('registrar_paciente', data);
    final rows = [result];
    if (rows.isEmpty) {
      throw Exception('No se pudo crear el paciente');
    }
    final created = Patient.fromJson(
      Map<String, dynamic>.from(rows.first as Map),
    );
    await logClinicalAction(
      accion: 'REGISTRO_PACIENTE',
      entidad: 'pacientes',
      entidadId: created.id,
      nuevo: created.toJson(),
      descripcion:
          'Alta de nuevo paciente: ${created.nombre} (${created.numeroExpediente})',
    );
    return created;
  }

  Future<void> updatePatient(Patient patient) async {
    AppLogger.log('SUPABASE_SERVICE.updatePatient(${patient.id})');
    final changed = await _client
        .from('pacientes')
        .update(patient.toJson())
        .eq('id', patient.id)
        .select('id');
    if (changed.isEmpty)
      throw StateError('No tiene permiso para editar este paciente');

    await logClinicalAction(
      accion: 'ACTUALIZAR_PACIENTE',
      entidad: 'pacientes',
      entidadId: patient.id,
      nuevo: patient.toJson(),
      descripcion: 'Actualización de datos del paciente: ${patient.nombre}',
    );
  }

  Future<void> deletePatient(String patientId) async {
    AppLogger.log('SUPABASE_SERVICE.deletePatient($patientId)');
    // Soft delete para mantener integridad de historial
    await _client
        .from('pacientes')
        .update({'is_active': false})
        .eq('id', patientId);
    await logClinicalAction(
      accion: 'BAJA_PACIENTE',
      entidad: 'pacientes',
      entidadId: patientId,
      descripcion: 'Desactivación/baja de paciente id: $patientId',
    );
  }

  // ─────────────────────────────────────────
  // CONTACTO DE EMERGENCIA
  // ─────────────────────────────────────────
  Future<ContactoEmergencia?> getContactoEmergencia(String pacienteId) async {
    AppLogger.log('SUPABASE_SERVICE.getContactoEmergencia($pacienteId)');
    final rows = await _client
        .from('contactos_emergencia')
        .select()
        .eq('paciente_id', pacienteId)
        .limit(1);
    if (rows.isEmpty) return null;
    return ContactoEmergencia.fromJson(rows.first);
  }

  Future<void> saveContactoEmergencia(ContactoEmergencia contacto) async {
    AppLogger.log(
      'SUPABASE_SERVICE.saveContactoEmergencia(${contacto.pacienteId})',
    );
    final payload = contacto.toJson()..remove('id');
    payload['empresa_id'] = OrganizationRepository.context.empresaId;
    if (OrganizationRepository.context.consultaOnly) {
      await _client
          .from('contactos_emergencia')
          .upsert(payload, onConflict: 'paciente_id');
      return;
    }
    await OrganizationRepository().operate('guardar_contacto', payload);
  }

  // ─────────────────────────────────────────
  // ESPECIALIDADES
  // ─────────────────────────────────────────
  Future<List<Especialidad>> getEspecialidades() async {
    AppLogger.log(
      'SUPABASE_SERVICE.getEspecialidades() → tabla especialidades',
    );
    final ctx = OrganizationRepository.context;
    if (ctx.consultaOnly) {
      final assignment = await _client
          .from('usuarios_sucursales')
          .select('especialidades')
          .eq('empresa_id', ctx.empresaId)
          .eq('sucursal_id', ctx.sucursalId)
          .eq('usuario_id', _client.auth.currentUser!.id)
          .eq('is_active', true)
          .maybeSingle();
      final ids = List<String>.from(
        assignment?['especialidades'] as List? ?? [],
      );
      if (ids.isEmpty) return [];
      final rows = await _client
          .from('especialidades')
          .select()
          .inFilter('id', ids)
          .order('nombre');
      return rows.map(Especialidad.fromJson).toList();
    }
    final enabled = await _client
        .from('sucursal_especialidades')
        .select('especialidad_id')
        .eq('empresa_id', ctx.empresaId)
        .eq('sucursal_id', ctx.sucursalId)
        .eq('is_active', true);
    var ids = enabled.map((e) => e['especialidad_id'] as String).toList();
    if (ctx.medico) {
      final doctor = await _client
          .from('medico_especialidades')
          .select('especialidad_id')
          .eq('empresa_id', ctx.empresaId)
          .eq('sucursal_id', ctx.sucursalId)
          .eq('medico_usuario_id', _client.auth.currentUser!.id)
          .eq('is_active', true);
      ids = ids
          .where((id) => doctor.any((e) => e['especialidad_id'] == id))
          .toList();
    }
    if (ids.isEmpty) return [];
    final rows = await _client
        .from('especialidades')
        .select()
        .inFilter('id', ids)
        .order('nombre');
    return rows.map(Especialidad.fromJson).toList();
  }

  Future<Especialidad> insertEspecialidad({
    required String nombre,
    bool esEmergencia = false,
  }) async {
    final clean = nombre.trim();
    if (clean.isEmpty)
      throw Exception('El nombre de la especialidad es obligatorio');
    AppLogger.log('SUPABASE_SERVICE.insertEspecialidad($clean)');
    final rows = await _client.from('especialidades').insert({
      'nombre': clean,
      'es_emergencia': esEmergencia,
    }).select();
    if (rows.isEmpty) throw Exception('No se pudo crear la especialidad');
    final created = Especialidad.fromJson(rows.first);
    await logClinicalAction(
      accion: 'CREAR_ESPECIALIDAD',
      entidad: 'especialidades',
      entidadId: created.id,
      nuevo: created.toJson(),
      descripcion: 'Nueva especialidad creada: ${created.nombre}',
    );
    return created;
  }

  Future<Especialidad> updateEspecialidad(Especialidad especialidad) async {
    final clean = especialidad.nombre.trim();
    if (clean.isEmpty)
      throw Exception('El nombre de la especialidad es obligatorio');
    AppLogger.log('SUPABASE_SERVICE.updateEspecialidad(${especialidad.id})');
    final rows = await _client
        .from('especialidades')
        .update({'nombre': clean, 'es_emergencia': especialidad.esEmergencia})
        .eq('id', especialidad.id)
        .select();
    if (rows.isEmpty) throw Exception('No se pudo actualizar la especialidad');
    final updated = Especialidad.fromJson(rows.first);
    await logClinicalAction(
      accion: 'ACTUALIZAR_ESPECIALIDAD',
      entidad: 'especialidades',
      entidadId: updated.id,
      nuevo: updated.toJson(),
      descripcion: 'Especialidad actualizada: ${updated.nombre}',
    );
    return updated;
  }

  Future<void> deleteEspecialidad(String especialidadId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteEspecialidad($especialidadId)');
    await _client.from('especialidades').delete().eq('id', especialidadId);
    await logClinicalAction(
      accion: 'ELIMINAR_ESPECIALIDAD',
      entidad: 'especialidades',
      entidadId: especialidadId,
      descripcion: 'Especialidad eliminada id: $especialidadId',
    );
  }

  // ─────────────────────────────────────────
  // CITAS
  // ─────────────────────────────────────────
  Future<Map<String, dynamic>> getReferralDirectory() async {
    final ctx = OrganizationRepository.context;
    return Map<String, dynamic>.from(
      await _client.rpc(
        'directorio_referencias',
        params: {
          'p_empresa_id': ctx.empresaId,
          'p_sucursal_origen_id': ctx.sucursalId,
        },
      ) as Map,
    );
  }

  Future<Map<String, dynamic>> getReceiverOccupation({
    required String clinicId,
    required String specialtyId,
    required String doctorId,
    required String date,
  }) async {
    final ctx = OrganizationRepository.context;
    return Map<String, dynamic>.from(
      await _client.rpc(
        'ocupacion_receptor',
        params: {
          'p_empresa_id': ctx.empresaId,
          'p_sucursal_origen_id': ctx.sucursalId,
          'p_sucursal_destino_id': clinicId,
          'p_especialidad_id': specialtyId,
          'p_medico_id': doctorId,
          'p_fecha': date,
        },
      ) as Map,
    );
  }

  Future<List<Appointment>> getAppointments() async {
    AppLogger.log('SUPABASE_SERVICE.getAppointments() → tabla citas');
    final ctx = OrganizationRepository.context;

    var query = _client
        .from('citas')
        .select('*')
        .eq('empresa_id', ctx.empresaId);
    if (!ctx.agenda) {
      query = query.eq('sucursal_id', ctx.sucursalId);
    }
    final rows = await query.order('fecha_cita').order('hora_cita');

    // citas no tiene FK a sucursales → resolvemos nombres por separado.
    Map<String, String> sucursalNames = {};
    if (ctx.agenda) {
      final sRows = await _client
          .from('sucursales')
          .select('id, nombre')
          .eq('empresa_id', ctx.empresaId);
      for (final s in sRows) {
        sucursalNames[s['id'] as String] = s['nombre'] as String;
      }
    }

    return rows.map((r) {
      final map = Map<String, dynamic>.from(r);
      final sid = map['sucursal_id'] as String?;
      if (sid != null && sucursalNames.containsKey(sid)) {
        map['sucursales'] = {'nombre': sucursalNames[sid]};
      }
      return Appointment.fromJson(map);
    }).toList();
  }

  Future<List<Appointment>> getAppointmentsByPatient(String patientId) async {
    AppLogger.log('SUPABASE_SERVICE.getAppointmentsByPatient($patientId)');
    final rows = await _client
        .from('citas')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .eq('sucursal_id', OrganizationRepository.context.sucursalId)
        .eq('paciente_id', patientId)
        .order('fecha_cita', ascending: false);
    return rows.map(Appointment.fromJson).toList();
  }

  Future<Appointment> insertAppointment(Appointment appointment) async {
    AppLogger.log(
      'SUPABASE_SERVICE.insertAppointment(${appointment.patientId})',
    );
    final payload = appointment.toJson()..remove('id');
    payload.addAll({
      'empresa_id': OrganizationRepository.context.empresaId,
      'sucursal_id': OrganizationRepository.context.sucursalId,
      'medico_usuario_id': _client.auth.currentUser!.id,
    });
    final rows = await _client.from('citas').insert(payload).select();
    if (rows.isEmpty) {
      throw Exception('No se pudo crear la cita');
    }
    final created = Appointment.fromJson(rows.first);
    await logClinicalAction(
      accion: 'AGENDAR_CITA',
      entidad: 'citas',
      entidadId: created.id,
      nuevo: created.toJson(),
      descripcion:
          'Cita agendada para el día ${created.fechaCita.day}/${created.fechaCita.month}/${created.fechaCita.year} a las ${created.horaCita}',
    );
    return created;
  }

  Future<void> updateAppointmentEstado(
    String appointmentId,
    String nuevoEstado, {
    String? consultaId,
    String? descripcionAudit,
  }) async {
    AppLogger.log(
      'SUPABASE_SERVICE.updateAppointmentEstado($appointmentId -> $nuevoEstado)',
    );
    final updateData = <String, dynamic>{'estado': nuevoEstado};
    if (consultaId != null) {
      updateData['consulta_id'] = consultaId;
    }
    final changed = await _client
        .from('citas')
        .update(updateData)
        .eq('id', appointmentId)
        .select('id');
    if (changed.isEmpty)
      throw StateError('Cita no disponible o membresía inactiva');

    await logClinicalAction(
      accion: 'CAMBIO_ESTADO_CITA',
      entidad: 'citas',
      entidadId: appointmentId,
      nuevo: updateData,
      descripcion:
          descripcionAudit ?? 'Cita actualizada a estado: $nuevoEstado',
    );
  }

  Future<void> deleteAppointment(String appointmentId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteAppointment($appointmentId)');
    await _client.from('citas').delete().eq('id', appointmentId);
  }

  // ─────────────────────────────────────────
  // CONSULTAS
  // ─────────────────────────────────────────
  Future<List<Consulta>> getConsultas(String patientId) async {
    AppLogger.log(
      'SUPABASE_SERVICE.getConsultas($patientId) → tabla consultas',
    );
    final rows = await _client
        .from('consultas')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .eq('sucursal_id', OrganizationRepository.context.sucursalId)
        .eq('paciente_id', patientId)
        .order('fecha_consulta', ascending: false);
    return rows.map(Consulta.fromJson).toList();
  }

  /// Consultas de una especialidad (FK especialidad_id).
  /// Usado por los módulos por especialidad para que cada apartado
  /// solo vea sus pacientes/citas/consultas.
  Future<List<Consulta>> getConsultasByEspecialidad(
    String especialidadId,
  ) async {
    AppLogger.log(
      'SUPABASE_SERVICE.getConsultasByEspecialidad($especialidadId)',
    );
    final rows = await _client
        .from('consultas')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .eq('sucursal_id', OrganizationRepository.context.sucursalId)
        .eq('especialidad_id', especialidadId)
        .order('fecha_consulta', ascending: false);
    return rows.map(Consulta.fromJson).toList();
  }

  Future<Consulta> insertConsulta(
    Consulta consulta, {
    String? citaOrigenId,
  }) async {
    AppLogger.log(
      'SUPABASE_SERVICE.insertConsulta(${consulta.pacienteId}, tipo: ${consulta.tipoConsulta})',
    );
    final payload = consulta.toJson()..remove('id');
    payload.addAll({
      'empresa_id': OrganizationRepository.context.empresaId,
      'sucursal_id': OrganizationRepository.context.sucursalId,
      'medico_usuario_id': _client.auth.currentUser!.id,
    });
    final result = await _client.rpc(
      'registrar_consulta',
      params: {'p_datos': payload, 'p_cita_id': citaOrigenId},
    );
    final created = Consulta.fromJson(Map<String, dynamic>.from(result as Map));

    final tipoTexto = created.tipoConsulta == 'emergencia'
        ? 'de Emergencia'
        : 'programada';
    final resultadoTexto = created.resultado != null
        ? ' con resultado: ${created.resultado}'
        : '';
    await logClinicalAction(
      accion: created.tipoConsulta == 'emergencia'
          ? 'CONSULTA_EMERGENCIA'
          : 'CONSULTA_ATENDIDA',
      entidad: 'consultas',
      entidadId: created.id,
      nuevo: created.toJson(),
      descripcion: 'Consulta médica $tipoTexto registrada$resultadoTexto',
    );

    return created;
  }

  Future<void> updateConsulta(Consulta consulta) async {
    AppLogger.log('SUPABASE_SERVICE.updateConsulta(${consulta.id})');
    final changed = await _client
        .from('consultas')
        .update(consulta.toJson())
        .eq('id', consulta.id)
        .select('id');
    if (changed.isEmpty)
      throw StateError('Consulta no disponible o sin autorización para editar');

    await logClinicalAction(
      accion: 'ACTUALIZAR_CONSULTA',
      entidad: 'consultas',
      entidadId: consulta.id,
      nuevo: consulta.toJson(),
      descripcion:
          'Consulta médica actualizada para paciente id: ${consulta.pacienteId}',
    );
  }

  Future<void> deleteConsulta(String consultaId) async {
    AppLogger.log('SUPABASE_SERVICE.deleteConsulta($consultaId)');
    await _client.from('consultas').delete().eq('id', consultaId);
  }

  // ─────────────────────────────────────────
  // INVENTARIO (WAREHOUSE)
  // ─────────────────────────────────────────
  Future<List<InventoryItem>> getInventoryItems() async {
    if (OrganizationRepository.context.consultaOnly) {
      final data = await OrganizationRepository().qrCatalog();
      return (data['productos'] as List)
          .map((r) => InventoryItem.fromJson(Map<String, dynamic>.from(r)))
          .toList();
    }
    AppLogger.log('SUPABASE_SERVICE.getInventoryItems() → tabla inventario');
    final rows = await _client
        .from('inventario')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .order('nombre');
    return rows.map(InventoryItem.fromJson).toList();
  }

  Future<InventoryItem> insertInventoryItem(InventoryItem item) async {
    AppLogger.log('SUPABASE_SERVICE.insertInventoryItem(${item.sku})');
    final payload = item.toJson()..remove('id');
    final result = await InventoryFlowRepository().execute(
      InventoryFlowRepository.operationId(),
      'guardar_producto',
      payload,
    );
    final row = await _client
        .from('inventario')
        .select()
        .eq('id', result['id'])
        .single();
    return InventoryItem.fromJson(row);
  }

  Future<void> updateInventoryItem(InventoryItem item) async {
    await InventoryFlowRepository().execute(
      InventoryFlowRepository.operationId(),
      'guardar_producto',
      item.toJson(),
    );
  }

  Future<void> deleteInventoryItem(String itemId) async {
    final row = await _client
        .from('inventario')
        .select()
        .eq('id', itemId)
        .single();
    row['is_active'] = false;
    await InventoryFlowRepository().execute(
      InventoryFlowRepository.operationId(),
      'guardar_producto',
      row,
    );
  }

  // ─────────────────────────────────────────
  // ESTANTERIAS
  // ─────────────────────────────────────────
  Future<List<Shelf>> getShelves() async {
    if (OrganizationRepository.context.consultaOnly) {
      final data = await OrganizationRepository().qrCatalog();
      return (data['estanterias'] as List)
          .map((r) => Shelf.fromJson(Map<String, dynamic>.from(r)))
          .toList();
    }
    AppLogger.log('SUPABASE_SERVICE.getShelves() → tabla estanterias');
    final ctx = OrganizationRepository.context;
    final rows = await _client
        .from('estanterias')
        .select()
        .eq('empresa_id', ctx.empresaId)
        .eq('sucursal_id', ctx.sucursalId)
        .order('codigo');
    return rows.map(Shelf.fromJson).toList();
  }

  Future<Shelf> insertShelf(Shelf shelf) async {
    AppLogger.log('SUPABASE_SERVICE.insertShelf(${shelf.codigo})');
    final payload = shelf.toJson()..remove('id');
    final result = await InventoryFlowRepository().execute(
      InventoryFlowRepository.operationId(),
      'guardar_ubicacion',
      payload,
    );
    final row = await _client
        .from('estanterias')
        .select()
        .eq('id', result['id'])
        .single();
    return Shelf.fromJson(row);
  }

  Future<void> updateShelf(Shelf shelf) async {
    AppLogger.log('SUPABASE_SERVICE.updateShelf(${shelf.id})');
    await _client.from('estanterias').update({
      'codigo': shelf.codigo,
      'capacidad': shelf.capacidad,
      'condiciones': shelf.condiciones,
      'is_active': shelf.isActive,
    }).eq('id', shelf.id);
  }

  Future<void> deleteShelf(String shelfId) async {
    final row = await _client
        .from('estanterias')
        .select()
        .eq('id', shelfId)
        .single();
    row['is_active'] = false;
    await InventoryFlowRepository().execute(
      InventoryFlowRepository.operationId(),
      'guardar_ubicacion',
      row,
    );
  }

  Future<List<ShelfCompartment>> getCompartments(String estanteriaId) async {
    AppLogger.log('SUPABASE_SERVICE.getCompartments($estanteriaId)');
    final rows = await _client
        .from('estante_compartimentos')
        .select()
        .eq('estanteria_id', estanteriaId)
        .order('compartimento');
    return rows.map((r) => ShelfCompartment.fromJson(Map<String, dynamic>.from(r))).toList();
  }

  Future<void> upsertCompartment(ShelfCompartment c) async {
    AppLogger.log('SUPABASE_SERVICE.upsertCompartment(${c.estanteriaId}/${c.compartimento})');
    await _client.from('estante_compartimentos').upsert(
      c.toJson(),
      onConflict: 'estanteria_id,compartimento',
    );
  }

  // ─────────────────────────────────────────
  // LOTES
  // ─────────────────────────────────────────
  Future<List<ProductLot>> getLots() async {
    if (OrganizationRepository.context.consultaOnly) {
      final data = await OrganizationRepository().qrCatalog();
      return (data['lotes'] as List)
          .map((r) => ProductLot.fromJson(Map<String, dynamic>.from(r)))
          .toList();
    }
    AppLogger.log('SUPABASE_SERVICE.getLots() → tabla lotes');
    final rows = await _client
        .from('lotes')
        .select()
        .eq('empresa_id', OrganizationRepository.context.empresaId)
        .order('fecha_ingreso', ascending: false);
    return rows.map(ProductLot.fromJson).toList();
  }

  Future<ProductLot> insertLot(ProductLot lot) async {
    AppLogger.log('SUPABASE_SERVICE.insertLot(${lot.numeroLote})');
    throw StateError('Use recepción y validación en el flujo de inventario');
  }

  Future<void> updateLot(ProductLot lot) async {
    throw StateError(
      'Use traslado o reubicación; el lote no tiene saldo ni ubicación propia',
    );
  }

  Future<void> deleteLot(String lotId) async {
    throw StateError('El historial de lotes se conserva; use bloqueo o baja');
  }

  // ─────────────────────────────────────────
  // AUDITORÍA (AUDIT_LOGS)
  // ─────────────────────────────────────────
  Future<void> insertAuditLog(AuditLog auditLog) async {
    AppLogger.log(
      'SUPABASE_SERVICE.insertAuditLog(${auditLog.accion} → ${auditLog.entidad})',
    );
    await _client.from('audit_logs').insert(auditLog.toJson());
  }

  /// Helper humano para registrar acciones clínicas en audit_logs.
  Future<void> logClinicalAction({
    required String accion,
    required String entidad,
    String? entidadId,
    Map<String, dynamic>? anterior,
    Map<String, dynamic>? nuevo,
    required String descripcion,
  }) async {
    // Persisted by database triggers with auth.uid(); the client cannot forge audit.
  }
}
