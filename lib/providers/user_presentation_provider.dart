/// Read-only projection of existing session and organization providers.
/// Shared presentation data for Settings and future global profile summaries.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';
import 'auth_provider.dart';
import '../repositories/organization_repository.dart';

final userPresentationProvider = Provider((ref) {
  final user = ref.watch(authProvider);
  final organization = user == null ? null : ref.watch(organizationContextProvider);
  return (
    user: user,
    organization: organization,
    manageCompany: organization?.administrador == true,
    manageWarehouse: organization?.warehouse == true || organization?.administrador == true,
    manageForms: organization?.medico == true && organization!.clinicaDisponible,
  );
});
