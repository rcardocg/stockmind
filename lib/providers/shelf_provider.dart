/// ═════════════════════════════════════════════
/// FILE: shelf_provider.dart
/// PURPOSE: Estado reactivo de las estanterías del almacén con Riverpod
/// STATUS: READY
/// NEXT PHASE: Capacidad y asignación de ubicaciones en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/shelf_model.dart';
import 'app_providers.dart';

// ╔════════════════════════╗
// ║ PROVIDERS / STATE      ║
// ╚════════════════════════╝

/// AsyncNotifier de las estanterías del almacén.
class ShelfNotifier extends AsyncNotifier<List<Shelf>> {
  @override
  Future<List<Shelf>> build() {
    return ref.watch(shelfRepositoryProvider).getShelves();
  }

  /// Recarga las estanterías desde la base de datos.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(shelfRepositoryProvider).getShelves(),
    );
  }

  /// Registra una nueva estantería, refresca la lista y devuelve la fila creada.
  Future<Shelf> addShelfAndReturn(Shelf shelf) async {
    final saved = await ref.read(shelfRepositoryProvider).addShelf(shelf);
    await refresh();
    return saved;
  }

  /// Registra una nueva estantería y refresca la lista.
  Future<void> addShelf(Shelf shelf) async {
    await ref.read(shelfRepositoryProvider).addShelf(shelf);
    await refresh();
  }

  /// Actualiza una estantería y refresca la lista.
  Future<void> updateShelf(Shelf shelf) async {
    await ref.read(shelfRepositoryProvider).updateShelf(shelf);
    await refresh();
  }

  /// Elimina una estantería y refresca la lista.
  Future<void> deleteShelf(String shelfId) async {
    await ref.read(shelfRepositoryProvider).deleteShelf(shelfId);
    await refresh();
  }
}

/// Lista reactiva de estanterías del almacén.
final shelvesProvider =
    AsyncNotifierProvider<ShelfNotifier, List<Shelf>>(
  ShelfNotifier.new,
);
