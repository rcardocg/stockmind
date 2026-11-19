import 'package:flutter/material.dart';

import 'route_names.dart';

/// One ordered definition for desktop, tablet and mobile clinical navigation.
enum ClinicalSection {
  home('Inicio', Icons.home_outlined, RouteNames.CLINIC_HOME),
  agenda('Agenda', Icons.calendar_month_outlined, RouteNames.APPOINTMENTS),
  patients('Pacientes', Icons.people_outline, RouteNames.PATIENTS_LIST),
  transfers('Traspasos', Icons.forward_to_inbox_outlined, RouteNames.transfers);

  const ClinicalSection(this.label, this.icon, this.route);
  final String label, route;
  final IconData icon;

  static ClinicalSection forRoute(String? route) {
    if (route == RouteNames.ADD_PATIENT || route == RouteNames.PATIENT_DETAIL) {
      return patients;
    }
    return values.where((section) => section.route == route).firstOrNull ??
        home;
  }
}
