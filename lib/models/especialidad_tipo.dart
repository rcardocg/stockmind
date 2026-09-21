/// ═════════════════════════════════════════════
/// FILE: especialidad_tipo.dart
/// PURPOSE: Enum de tipos de especialidad + scope temporal de módulo clínico.
/// STATUS: READY
/// ═════════════════════════════════════════════

// ╔════════════════════════╗
/// MODELS / ENUMS
// ╚════════════════════════╝

import 'especialidad_model.dart';

/// Tipos de formulario/visibilidad por especialidad.
///
/// El esqueleto clínico ([ConsultaFormScreen]) es único y reutilizado;
/// cada apartado solo resuelve su [EspecialidadTipo] y monta el slot
/// de campos correspondiente. Nuevas especialidades agregan aquí su
/// variante + su sección dedicada, sin duplicar el núcleo.
enum EspecialidadTipo {
  general,
  ginecologia,
  emergencia,
}

/// Scope temporal del módulo clínico (login DEV → ClinicHome).
///
/// `todas` = comportamiento actual sin filtro.
/// `ginecologia` / `emergencia` = filtrar citas + consultas + pacientes
/// por la FK `especialidad_id` resuelta post-login.
enum ClinicScope {
  todas,
  ginecologia,
  emergencia;

  static ClinicScope fromArg(Object? args) {
    if (args is Map && args['scope'] is String) {
      return ClinicScope.fromKey(args['scope'] as String);
    }
    if (args is String) return ClinicScope.fromKey(args);
    return ClinicScope.todas;
  }

  static ClinicScope fromKey(String? key) {
    switch (key?.toLowerCase()) {
      case 'gine':
      case 'ginecologia':
      case 'ginecología':
      case 'clinic-gine':
        return ClinicScope.ginecologia;
      case 'emer':
      case 'emergencia':
      case 'clinic-emer':
        return ClinicScope.emergencia;
      default:
        return ClinicScope.todas;
    }
  }

  String get key {
    switch (this) {
      case ClinicScope.ginecologia:
        return 'gine';
      case ClinicScope.emergencia:
        return 'emer';
      case ClinicScope.todas:
        return 'todas';
    }
  }

  EspecialidadTipo get tipo {
    switch (this) {
      case ClinicScope.ginecologia:
        return EspecialidadTipo.ginecologia;
      case ClinicScope.emergencia:
        return EspecialidadTipo.emergencia;
      case ClinicScope.todas:
        return EspecialidadTipo.general;
    }
  }
}

/// Resuelve el tipo de formulario desde la especialidad (FK).
EspecialidadTipo tipoDeEspecialidad(Especialidad e) {
  if (e.isGinecologia) return EspecialidadTipo.ginecologia;
  if (e.esEmergencia) return EspecialidadTipo.emergencia;
  final n = e.nombre.toLowerCase();
  if (n.contains('emerg') || n.contains('urgenc')) {
    return EspecialidadTipo.emergencia;
  }
  return EspecialidadTipo.general;
}

/// Infiere el tipo desde las claves de `datos_adicionales`
/// (compatibilidad con consultas ya guardadas).
EspecialidadTipo tipoDeDatosAdicionales(Map<String, dynamic>? datos) {
  if (datos == null || datos.isEmpty) return EspecialidadTipo.general;
  const gineKeys = {
    'g', 'p', 'a', 'c', 'fpp', 'ur', 'altura_uterina', 'frecuencia_fetal'
  };
  if (datos.keys.any(gineKeys.contains)) return EspecialidadTipo.ginecologia;
  return EspecialidadTipo.general;
}

/// Resuelve la FK `especialidad_id` del scope contra el catálogo
/// cargado post-login. Retorna null si el catálogo aún no carga o
/// si la especialidad no existe (el caller muestra fallback).
String? scopeEspecialidadId(List<Especialidad> lista, ClinicScope scope) {
  switch (scope) {
    case ClinicScope.todas:
      return null;
    case ClinicScope.ginecologia:
      for (final e in lista) {
        if (e.isGinecologia) return e.id;
      }
      return null;
    case ClinicScope.emergencia:
      final em = Especialidad.findEmergencia(lista);
      return em?.id;
  }
}
