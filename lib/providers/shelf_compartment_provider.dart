/// ═════════════════════════════════════════════
/// FILE: shelf_compartment_provider.dart
/// PURPOSE: Estado reactivo de los compartimentos de una estantería con Riverpod
/// STATUS: READY
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/shelf_compartment_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

class ShelfCompartmentNotifier
    extends FamilyAsyncNotifier<List<ShelfCompartment>, String> {
  @override
  Future<List<ShelfCompartment>> build(String estanteriaId) {
    return ref.watch(shelfRepositoryProvider).getCompartments(estanteriaId);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(shelfRepositoryProvider).getCompartments(arg),
    );
  }

  Future<void> upsert(ShelfCompartment c) async {
    await ref.read(shelfRepositoryProvider).upsertCompartment(c);
    await refresh();
  }
}

/// Compartimentos de una estantería por su ID.
final shelfCompartmentsProvider = AsyncNotifierProviderFamily<
    ShelfCompartmentNotifier, List<ShelfCompartment>, String>(
  ShelfCompartmentNotifier.new,
);
