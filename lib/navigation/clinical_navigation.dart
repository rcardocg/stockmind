import 'package:flutter/material.dart';

import 'route_names.dart';

/// One ordered definition for desktop, tablet and mobile clinical navigation.
enum ClinicalSection {
  home('Inicio', Icons.home_outlined, RouteNames.CLINIC_HOME, false),
  censo('Censo', Icons.format_list_bulleted_outlined, RouteNames.chivoCenso, true),
  agenda('Agenda', Icons.calendar_month_outlined, RouteNames.APPOINTMENTS, false),
  patients('Pacientes', Icons.people_outline, RouteNames.PATIENTS_LIST, false),
  transfers('Traspasos', Icons.forward_to_inbox_outlined, RouteNames.transfers, false);

  const ClinicalSection(this.label, this.icon, this.route, this.soloMedico);
  final String label, route;
  final IconData icon;
  /// true = not shown to pure-agenda (assistant) users.
  final bool soloMedico;

  /// Sections visible for the given context. Pass null in development mode.
  static List<ClinicalSection> visibles({bool medico = true}) =>
      values.where((s) => !s.soloMedico || medico).toList();

  static ClinicalSection forRoute(String? route, {bool medico = true}) {
    if (route == RouteNames.ADD_PATIENT || route == RouteNames.PATIENT_DETAIL) {
      return patients;
    }
    if (route == RouteNames.chivoDetalle) return censo;
    return visibles(medico: medico)
            .where((s) => s.route == route)
            .firstOrNull ??
        home;
  }
}
