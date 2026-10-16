import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';

/// Temporary local access to inspect profiles; never represents a Supabase session.
final developmentRoleProvider = StateProvider<UserRole?>((ref) => null);
