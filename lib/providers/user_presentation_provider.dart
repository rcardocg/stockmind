/// Read-only projection of existing session and organization providers.
/// Shared presentation data for Settings and future global profile summaries.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';
import 'auth_provider.dart';
import 'development_provider.dart';
import '../repositories/organization_repository.dart';

final userPresentationProvider = Provider((ref) {
  final development = kDebugMode ? ref.watch(developmentRoleProvider) : null;
  final user = development == null ? ref.watch(authProvider) : null;
  // A cleared session must never keep an old company's tools visible.
  final organization = user == null || development != null
      ? null
      : ref.watch(organizationContextProvider);
  return (
    user: user,
    organization: organization,
    development: development,
    manageCompany:
        organization?.administrador == true || development == UserRole.ADMIN,
    manageWarehouse:
        organization?.warehouse == true ||
        development == UserRole.ADMIN ||
        development == UserRole.WAREHOUSE,
    manageForms:
        organization?.medico == true && organization!.clinicaDisponible,
  );
});
