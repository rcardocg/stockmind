/// ═════════════════════════════════════════════
/// FILE: patients_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda de pacientes en la clínica
/// STATUS: READY
/// NEXT PHASE: Búsqueda avanzada en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../providers/patient_provider.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/patient_card.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class PatientsListScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: PatientsListScreen
  /// PURPOSE: Directorio de pacientes registrados
  /// ROLE: CLINIC
  /// ─────────────────────────────────────
  const PatientsListScreen({super.key});

  @override
  ConsumerState<PatientsListScreen> createState() => _PatientsListScreenState();
}

class _PatientsListScreenState extends ConsumerState<PatientsListScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  String _query = '';

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final patientsAsync = ref.watch(patientsProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Directorio de Pacientes',
        role: UserRole.CLINIC,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Nuevo Paciente'),
        onPressed: () => Navigator.pushNamed(context, RouteNames.ADD_PATIENT),
      ),
      body: patientsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error al cargar pacientes:\n$e',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (patients) {
          final filtered = patients
              .where((p) =>
                  _query.isEmpty ||
                  p.nombre.toLowerCase().contains(_query.toLowerCase()) ||
                  p.numeroExpediente.toLowerCase().contains(_query.toLowerCase()) ||
                  (p.email ?? '').toLowerCase().contains(_query.toLowerCase()))
              .toList();

          return RefreshIndicator(
            onRefresh: () => ref.read(patientsProvider.notifier).refresh(),
            child: Column(
              children: [
                // Búsqueda
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre, expediente o correo…',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                // Lista
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('Sin pacientes registrados.'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final patient = filtered[index];
                            return PatientCard(
                              patient: patient,
                              onTap: () => Navigator.pushNamed(
                                context,
                                RouteNames.PATIENT_DETAIL,
                                arguments: patient,
                              ),
                            );
                          },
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