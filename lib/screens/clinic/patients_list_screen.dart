/// ═════════════════════════════════════════════
/// FILE: patients_list_screen.dart
/// PURPOSE: Pantalla de listado y búsqueda de pacientes en la clínica
/// STATUS: READY
/// NEXT PHASE: Búsqueda avanzada en Fase 2
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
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

  Future<void> _refresh() => ref.read(patientsProvider.notifier).refresh();

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final patientsAsync = ref.watch(patientsProvider);
    final citasAsync = ref.watch(appointmentsProvider);
    final espLista = ref.watch(especialidadesProvider).valueOrNull ?? const [];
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

    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.patients,
      clinicalScope: scope,
      appBar: CustomAppBar(
        title: titulo,
        role: UserRole.CLINIC,
        // Reserva espacio para título, rol y organización con texto ampliado.
        toolbarHeight: 72 * MediaQuery.textScalerOf(context).scale(18) / 18,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, AppTheme.contentMaxWidth),
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: AppTheme.pagePadding,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final search = TextField(
                            onChanged: (value) =>
                                setState(() => _query = value),
                            decoration: const InputDecoration(
                              labelText: 'Buscar pacientes',
                              hintText: 'Nombre, expediente o correo',
                              prefixIcon: Icon(Icons.search),
                            ),
                          );
                          final actions = Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              OutlinedButton.icon(
                                onPressed: patientsAsync.isLoading
                                    ? null
                                    : _refresh,
                                icon: Icon(Icons.refresh_rounded),
                                label: Text('Actualizar'),
                              ),
                              FilledButton.icon(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  RouteNames.ADD_PATIENT,
                                ),
                                icon: Icon(Icons.person_add_alt_1_rounded),
                                label: Text('Nuevo Paciente'),
                              ),
                            ],
                          );
                          if (constraints.maxWidth >= 800 &&
                              MediaQuery.textScalerOf(context).scale(14) <=
                                  21) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: search),
                                const SizedBox(width: 16),
                                actions,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              search,
                              const SizedBox(height: 16),
                              actions,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  patientsAsync.when(
                    loading: () => const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: AppTheme.pagePadding,
                          child: Text(
                            'Error al cargar pacientes:\n$e',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                    data: (patients) {
                      // Scope por FK: solo pacientes con citas o consultas en el área.
                      final citasIds = <String>{};
                      for (final c in citasAsync.valueOrNull ?? const []) {
                        if (scopeId == null || c.especialidadId == scopeId) {
                          citasIds.add(c.patientId);
                        }
                      }
                      final consultasIds = <String>{};
                      for (final c
                          in consultasScopeAsync?.valueOrNull ?? const []) {
                        consultasIds.add(c.pacienteId);
                      }
                      final enScope = {...citasIds, ...consultasIds};
                      final scoped = scopeId == null
                          ? patients
                          : patients
                                .where((p) => enScope.contains(p.id))
                                .toList();
                      final filtered = scoped
                          .where(
                            (p) =>
                                _query.isEmpty ||
                                p.nombre.toLowerCase().contains(
                                  _query.toLowerCase(),
                                ) ||
                                p.numeroExpediente.toLowerCase().contains(
                                  _query.toLowerCase(),
                                ) ||
                                (p.email ?? '').toLowerCase().contains(
                                  _query.toLowerCase(),
                                ),
                          )
                          .toList();

                      return SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  _query.isEmpty
                                      ? '${filtered.length} ${filtered.length == 1 ? 'paciente' : 'pacientes'}'
                                      : '${filtered.length} de ${scoped.length} pacientes',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: AppTheme.colors(context)
                                            .textSecondary,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          if (filtered.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Padding(
                                  padding: AppTheme.pagePadding,
                                  child: Text(
                                    scoped.isEmpty
                                        ? 'Sin pacientes registrados en este directorio.'
                                        : 'No hay pacientes que coincidan con la búsqueda.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.only(bottom: 16),
                              sliver: SliverList.builder(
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
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
