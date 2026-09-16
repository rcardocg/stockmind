/// ═════════════════════════════════════════════
/// FILE: medicines_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda de medicamentos en almacén
/// STATUS: READY
/// NEXT PHASE: Filtros por categoría y acciones editar/despachar en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../providers/medicine_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/medicine_card.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class MedicinesListScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: MedicinesListScreen
  /// PURPOSE: Listado y búsqueda de medicamentos
  /// ROLE: WAREHOUSE
  /// ─────────────────────────────────────
  const MedicinesListScreen({super.key});

  @override
  ConsumerState<MedicinesListScreen> createState() => _MedicinesListScreenState();
}

class _MedicinesListScreenState extends ConsumerState<MedicinesListScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  String _query = '';

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final medicinesAsync = ref.watch(medicinesProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Lista de Medicamentos',
        role: UserRole.WAREHOUSE,
      ),
      body: medicinesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error al cargar medicamentos:\n$e',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (medicines) {
          final filtered = medicines
              .where((m) =>
                  _query.isEmpty ||
                  m.name.toLowerCase().contains(_query.toLowerCase()) ||
                  m.sku.toLowerCase().contains(_query.toLowerCase()))
              .toList();

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(medicinesProvider.notifier).refresh(),
            child: Column(
              children: [
                // Búsqueda
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre o SKU…',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                // Lista
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('Sin medicamentos registrados.'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) =>
                              MedicineCard(medicine: filtered[index]),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}