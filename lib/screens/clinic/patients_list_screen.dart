/// ═════════════════════════════════════════════
/// FILE: patients_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda de pacientes en la clínica
/// STATUS: READY
/// NEXT PHASE: Búsqueda avanzada en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/especialidad_tipo.dart';
import '../../navigation/route_names.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/consulta_provider.dart';
import '../../providers/especialidad_provider.dart';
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
  final ClinicScope scopeInicial;

  const PatientsListScreen({super.key, this.scopeInicial = ClinicScope.todas});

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
    final citasAsync = ref.watch(appointmentsProvider);
    final espLista =
        ref.watch(especialidadesProvider).valueOrNull ?? const [];
    final scope = widget.scopeInicial != ClinicScope.todas
        ? widget.scopeInicial
        : ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
    final scopeId = scopeEspecialidadId(espLista, scope);
    final consultasScopeAsync = scopeId == null
        ? null
        : ref.watch(consultasPorEspecialidadProvider(scopeId));
    final titulo = switch (scope) {
      ClinicScope.ginecologia => 'Pacientes Ginecología',
      ClinicScope.emergencia => 'Pacientes Emergencia',
      ClinicScope.todas => 'Directorio de Pacientes',
    };

    return Scaffold(
      appBar: CustomAppBar(
        title: titulo,
        role: UserRole.CLINIC,
      ),
      floatingActionButton: FloatingActionButton.extended(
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
          // Scope por FK: solo pacientes con citas o consultas en el área.
          final citasIds = <String>{};
          for (final c
              in citasAsync.valueOrNull ?? const []) {
            if (scopeId == null || c.especialidadId == scopeId) {
              citasIds.add(c.patientId);
            }
          }
          final consultasIds = <String>{};
          for (final c in consultasScopeAsync?.valueOrNull ?? const []) {
            consultasIds.add(c.pacienteId);
          }
          final enScope = {...citasIds, ...consultasIds};
          final scoped = scopeId == null
              ? patients
              : patients.where((p) => enScope.contains(p.id)).toList();
          final filtered = scoped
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
                                arguments: scope == ClinicScope.todas
                                    ? patient
                                    : {
                                        'patient': patient,
                                        'scope': scope.key,
                                      },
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
