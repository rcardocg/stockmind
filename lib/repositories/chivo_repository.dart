/// Data-access layer for the hospital census (chivo) module.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chivo_model.dart';

class ChivoRepository {
  SupabaseClient get _client => Supabase.instance.client;
  String get _uid => _client.auth.currentUser!.id;

  // ── Census ──────────────────────────────────────────────────────────────────

  Future<List<Hospitalizacion>> censo(String empresaId) async {
    final rows = await _client.rpc(
      'censo_hospitalario',
      params: {'p_empresa_id': empresaId},
    ) as List;
    return rows
        .map((r) => Hospitalizacion.fromCenso(r as Map<String, dynamic>))
        .toList();
  }

  // ── Admission / Discharge ───────────────────────────────────────────────────

  Future<Hospitalizacion> admitir({
    required String empresaId,
    required String sucursalId,
    required String pacienteId,
    String? camaId,
    String? motivoIngreso,
  }) async {
    final row = await _client
        .from('hospitalizaciones')
        .insert({
          'empresa_id': empresaId,
          'sucursal_id': sucursalId,
          'paciente_id': pacienteId,
          if (camaId != null) 'cama_id': camaId,
          if (motivoIngreso != null) 'motivo_ingreso': motivoIngreso,
          'medico_responsable_id': _uid,
          'is_active': true,
        })
        .select()
        .single();
    return Hospitalizacion(
      id: row['id'] as String,
      empresaId: row['empresa_id'] as String,
      sucursalId: row['sucursal_id'] as String,
      pacienteId: row['paciente_id'] as String,
      camaId: row['cama_id'] as String?,
      ingresoEn: DateTime.parse(row['ingreso_en'] as String),
      isActive: true,
      pendientesActivos: 0,
      motivoIngreso: row['motivo_ingreso'] as String?,
    );
  }

  Future<void> reasignarCama(String hospitalizacionId, String? camaId) async {
    await _client
        .from('hospitalizaciones')
        .update({'cama_id': camaId})
        .eq('id', hospitalizacionId);
  }

  Future<void> darDeAlta(String hospitalizacionId) async {
    await _client
        .from('hospitalizaciones')
        .update({'is_active': false, 'egreso_en': DateTime.now().toIso8601String()})
        .eq('id', hospitalizacionId);
  }

  // ── Beds ────────────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> camas(String sucursalId) async {
    final rows = await _client
        .from('camas')
        .select('id, codigo, nombre, habitacion_id, is_active, habitaciones(codigo, nombre)')
        .eq('sucursal_id', sucursalId)
        .eq('is_active', true)
        .order('codigo');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<List<Map<String, dynamic>>> camasDisponibles(String sucursalId) async {
    final occupied = await _client
        .from('hospitalizaciones')
        .select('cama_id')
        .eq('sucursal_id', sucursalId)
        .eq('is_active', true)
        .not('cama_id', 'is', null);
    final occupiedIds = (occupied as List)
        .map((r) => (r as Map)['cama_id'] as String)
        .toSet();
    final all = await camas(sucursalId);
    return all.where((c) => !occupiedIds.contains(c['id'] as String)).toList();
  }

  Future<Map<String, dynamic>> crearCama({
    required String empresaId,
    required String sucursalId,
    required String codigo,
    String? nombre,
    String? habitacionId,
  }) async {
    final row = await _client
        .from('camas')
        .insert({
          'empresa_id': empresaId,
          'sucursal_id': sucursalId,
          'codigo': codigo,
          if (nombre != null) 'nombre': nombre,
          if (habitacionId != null) 'habitacion_id': habitacionId,
        })
        .select()
        .single();
    return row as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> habitaciones(String sucursalId) async {
    final rows = await _client
        .from('habitaciones')
        .select('id, codigo, nombre')
        .eq('sucursal_id', sucursalId)
        .eq('is_active', true)
        .order('codigo');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  // ── Diagnósticos ────────────────────────────────────────────────────────────

  Future<List<ChivoDiagnostico>> diagnosticos(String hospitalizacionId) async {
    final rows = await _client
        .from('chivo_diagnosticos')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at');
    return (rows as List)
        .map((r) => ChivoDiagnostico.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<ChivoDiagnostico> addDiagnostico(
    String hospitalizacionId,
    String descripcion, {
    String? estado,
  }) async {
    final row = await _client
        .from('chivo_diagnosticos')
        .insert({
          'hospitalizacion_id': hospitalizacionId,
          'descripcion': descripcion,
          if (estado != null) 'estado': estado,
          'registrado_por': _uid,
        })
        .select()
        .single();
    return ChivoDiagnostico.fromJson(row as Map<String, dynamic>);
  }

  Future<void> deleteDiagnostico(String id) async {
    await _client.from('chivo_diagnosticos').delete().eq('id', id);
  }

  // ── Signos Vitales ──────────────────────────────────────────────────────────

  Future<List<ChivoSignosVitales>> signosVitales(
    String hospitalizacionId,
  ) async {
    final rows = await _client
        .from('chivo_signos_vitales')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('medido_en', ascending: false);
    return (rows as List)
        .map((r) => ChivoSignosVitales.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<ChivoSignosVitales> addSignosVitales(
    String hospitalizacionId, {
    double? paSistolica,
    double? paDiastolica,
    double? frecuenciaCardiaca,
    double? frecuenciaRespiratoria,
    double? temperatura,
    double? saturacionOxigeno,
  }) async {
    final row = await _client
        .from('chivo_signos_vitales')
        .insert({
          'hospitalizacion_id': hospitalizacionId,
          if (paSistolica != null) 'pa_sistolica': paSistolica,
          if (paDiastolica != null) 'pa_diastolica': paDiastolica,
          if (frecuenciaCardiaca != null)
            'frecuencia_cardiaca': frecuenciaCardiaca,
          if (frecuenciaRespiratoria != null)
            'frecuencia_respiratoria': frecuenciaRespiratoria,
          if (temperatura != null) 'temperatura': temperatura,
          if (saturacionOxigeno != null)
            'saturacion_oxigeno': saturacionOxigeno,
          'medido_en': DateTime.now().toIso8601String(),
          'registrado_por': _uid,
        })
        .select()
        .single();
    return ChivoSignosVitales.fromJson(row as Map<String, dynamic>);
  }

  // ── Laboratorios ────────────────────────────────────────────────────────────

  Future<List<ChivoLaboratorio>> laboratorios(String hospitalizacionId) async {
    final rows = await _client
        .from('chivo_laboratorios')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => ChivoLaboratorio.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<ChivoLaboratorio> addLaboratorio(
    String hospitalizacionId, {
    required String nombreEstudio,
    String? resultado,
    String? unidad,
    DateTime? fechaMuestra,
    String? observaciones,
  }) async {
    final row = await _client
        .from('chivo_laboratorios')
        .insert({
          'hospitalizacion_id': hospitalizacionId,
          'nombre_estudio': nombreEstudio,
          if (resultado != null) 'resultado': resultado,
          if (unidad != null) 'unidad': unidad,
          if (fechaMuestra != null)
            'fecha_muestra': fechaMuestra.toIso8601String(),
          if (observaciones != null) 'observaciones': observaciones,
          'registrado_por': _uid,
        })
        .select()
        .single();
    return ChivoLaboratorio.fromJson(row as Map<String, dynamic>);
  }

  // ── Dieta ────────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> dieta(String hospitalizacionId) async {
    final rows = await _client
        .from('chivo_dieta')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at', ascending: false)
        .limit(1);
    final list = rows as List;
    if (list.isEmpty) return null;
    return list.first as Map<String, dynamic>;
  }

  Future<void> setDieta(String hospitalizacionId, String descripcion) async {
    // Upsert: one diet record per hospitalization (latest wins)
    await _client.from('chivo_dieta').insert({
      'hospitalizacion_id': hospitalizacionId,
      'descripcion': descripcion,
      'registrado_por': _uid,
    });
  }

  // ── Especiales ───────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> especiales(
    String hospitalizacionId,
  ) async {
    final rows = await _client
        .from('chivo_especiales')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> addEspecial(
    String hospitalizacionId,
    String descripcion,
  ) async {
    await _client.from('chivo_especiales').insert({
      'hospitalizacion_id': hospitalizacionId,
      'descripcion': descripcion,
      'registrado_por': _uid,
    });
  }

  Future<void> deleteEspecial(String id) async {
    await _client.from('chivo_especiales').delete().eq('id', id);
  }

  // ── Tratamiento ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> tratamiento(String hospitalizacionId) async {
    final rows = await _client
        .from('chivo_tratamiento')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at', ascending: false)
        .limit(1);
    final list = rows as List;
    if (list.isEmpty) return null;
    return list.first as Map<String, dynamic>;
  }

  Future<void> setTratamiento(
    String hospitalizacionId,
    String indicacion,
  ) async {
    await _client.from('chivo_tratamiento').insert({
      'hospitalizacion_id': hospitalizacionId,
      'indicacion': indicacion,
      'registrado_por': _uid,
    });
  }

  // ── Pendientes ───────────────────────────────────────────────────────────────

  Future<List<ChivoPendiente>> pendientes(String hospitalizacionId) async {
    final rows = await _client
        .from('chivo_pendientes')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('created_at');
    return (rows as List)
        .map((r) => ChivoPendiente.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<ChivoPendiente> addPendiente(
    String hospitalizacionId,
    String descripcion,
  ) async {
    final row = await _client
        .from('chivo_pendientes')
        .insert({
          'hospitalizacion_id': hospitalizacionId,
          'descripcion': descripcion,
          'estado': 'pending',
          'created_by': _uid,
        })
        .select()
        .single();
    return ChivoPendiente.fromJson(row as Map<String, dynamic>);
  }

  Future<void> updatePendienteEstado(String id, String estado) async {
    await _client.from('chivo_pendientes').update({
      'estado': estado,
      if (estado == 'completed') ...{
        'completed_by': _uid,
        'completed_at': DateTime.now().toIso8601String(),
      },
    }).eq('id', id);
  }

  Future<void> deletePendiente(String id) async {
    await _client.from('chivo_pendientes').delete().eq('id', id);
  }

  // ── Procedimientos ───────────────────────────────────────────────────────────

  Future<List<ChivoProcedimiento>> procedimientos(
    String hospitalizacionId,
  ) async {
    final rows = await _client
        .from('chivo_procedimientos')
        .select()
        .eq('hospitalizacion_id', hospitalizacionId)
        .order('realizado_en', ascending: false);
    return (rows as List)
        .map((r) => ChivoProcedimiento.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<ChivoProcedimiento> addProcedimiento(
    String hospitalizacionId,
    String descripcion,
  ) async {
    final row = await _client
        .from('chivo_procedimientos')
        .insert({
          'hospitalizacion_id': hospitalizacionId,
          'descripcion': descripcion,
          'realizado_en': DateTime.now().toIso8601String(),
          'registrado_por': _uid,
        })
        .select()
        .single();
    return ChivoProcedimiento.fromJson(row as Map<String, dynamic>);
  }

  // ── Médicos tratantes ────────────────────────────────────────────────────────

  Future<List<ChivoMedico>> medicosTratantes(String hospitalizacionId) async {
    final rows = await _client.rpc(
      'medicos_tratantes',
      params: {'p_hospitalizacion_id': hospitalizacionId},
    );
    return (rows as List)
        .map((r) => ChivoMedico.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  // ── Turnos ───────────────────────────────────────────────────────────────────

  Future<TurnoMedico?> turnoActivo(String empresaId) async {
    final rows = await _client
        .from('turnos_medicos')
        .select()
        .eq('empresa_id', empresaId)
        .eq('medico_id', _uid)
        .eq('estado', 'active')
        .limit(1);
    final list = rows as List;
    if (list.isEmpty) return null;
    return TurnoMedico.fromJson(list.first as Map<String, dynamic>);
  }

  Future<TurnoMedico> iniciarTurno(String empresaId, String sucursalId) async {
    final row = await _client
        .from('turnos_medicos')
        .insert({
          'empresa_id': empresaId,
          'sucursal_id': sucursalId,
          'medico_id': _uid,
          'inicio_en': DateTime.now().toIso8601String(),
          'estado': 'active',
        })
        .select()
        .single();
    return TurnoMedico.fromJson(row as Map<String, dynamic>);
  }

  Future<void> cerrarTurno(String turnoId) async {
    await _client.from('turnos_medicos').update({
      'estado': 'completed',
      'fin_en': DateTime.now().toIso8601String(),
    }).eq('id', turnoId);
  }
}
