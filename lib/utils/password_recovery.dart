/// Reuses Login's existing Supabase recovery request and redirect contract.
library;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> requestPasswordRecovery(String email) {
  const redirect = String.fromEnvironment('AUTH_REDIRECT_URL');
  final base = Uri.parse(redirect.isNotEmpty ? redirect : Uri.base.toString());
  return Supabase.instance.client.auth.resetPasswordForEmail(
    email.trim(),
    redirectTo: (redirect.isNotEmpty || kIsWeb)
        ? base
              .replace(
                fragment: '',
                queryParameters: {
                  ...base.queryParameters,
                  'stockmind_recovery': '1',
                },
              )
              .toString()
        : null,
  );
}
