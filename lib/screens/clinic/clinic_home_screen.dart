/// ═════════════════════════════════════════════
/// FILE: clinic_home_screen.dart
/// PURPOSE: Panel principal de atención clínica (Sala de espera, citas de hoy y emergencias)
/// STATUS: READY
/// NEXT PHASE: Métricas avanzadas de productividad médica en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/appointment_model.dart';
import '../../models/enums.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../navigation/route_names.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../providers/development_provider.dart';
import '../../repositories/organization_repository.dart';
import '../organization/organization_forms_screen.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/custom_app_bar.dart';
import 'consulta_form_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class ClinicHomeScreen extends ConsumerStatefulWidget {
  /// Scope temporal del módulo (login DEV). `todas` = sin filtro.
  final ClinicScope scopeInicial;

  const ClinicHomeScreen({super.key, this.scopeInicial = ClinicScope.todas});

  @override
  ConsumerState<ClinicHomeScreen> createState() => _ClinicHomeScreenState();
}

class _ClinicHomeScreenState extends ConsumerState<ClinicHomeScreen> {
  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Future<void> _iniciarTriajeModal(
    Appointment cita,
    Patient paciente,
    ClinicScope scope,
  ) async {
    final paCtrl = TextEditingController();
    final fcCtrl = TextEditingController();
    final tempCtrl = TextEditingController();
    final pesoCtrl = TextEditingController();
    final altCtrl = TextEditingController();
    final quejaCtrl = TextEditingController(text: cita.motivo ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'Triaje: ${paciente.nombre}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Registra la llegada y signos vitales preliminares antes de pasar al médico.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: paCtrl,
                        decoration: const InputDecoration(
                          labelText: 'P. Arterial',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fcCtrl,
                        decoration: const InputDecoration(
                          labelText: 'FC (lpm)',
                          isDense: true,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: tempCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Temp (°C)',
                          isDense: true,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: pesoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Peso (kg)',
                          isDense: true,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: quejaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Motivo / Síntomas principales',
                    isDense: true,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.check_rounded, size: 16),
              label: const Text('Confirmar Triaje'),
            ),
          ],
        );
      },
    );

    if (result == true && mounted) {
      // Cambiar estado a triaje
      await ref
          .read(appointmentsProvider.notifier)
          .cambiarEstado(
            cita.id,
            'triaje',
            descripcionAudit:
                'Triaje realizado para ${paciente.nombre}. PA: ${paCtrl.text}, Temp: ${tempCtrl.text}',
          );

      // Preguntar si desea abrir la consulta de inmediato
      if (mounted) {
        final atenderAhora = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Triaje Registrado'),
            content: Text(
              'El paciente "${paciente.nombre}" está listo. ¿Deseas iniciar la consulta médica ahora?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Dejar en Espera'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Iniciar Consulta'),
              ),
            ],
          ),
        );

        if (atenderAhora == true && mounted) {
          _abrirConsulta(
            cita: cita,
            paciente: paciente,
            scope: scope,
            pa: paCtrl.text,
            fc: int.tryParse(fcCtrl.text),
            temp: double.tryParse(tempCtrl.text),
            peso: double.tryParse(pesoCtrl.text),
            alt: double.tryParse(altCtrl.text),
            queja: quejaCtrl.text,
          );
        }
      }
    }
  }

  void _abrirConsulta({
    required Appointment cita,
    required Patient paciente,
    required ClinicScope scope,
    String? pa,
    int? fc,
    double? temp,
    double? peso,
    double? alt,
    String? queja,
  }) {
    if (cita.estado != 'en_atencion') {
      ref
          .read(appointmentsProvider.notifier)
          .cambiarEstado(
            cita.id,
            'en_atencion',
            descripcionAudit:
                'Médico inició consulta para paciente ${paciente.nombre}',
          );
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultaFormScreen(
          params: ConsultaFormParams(
            patient: paciente,
            citaOrigen: cita,
            isEmergencia: false,
            especialidadIdInicial: cita.especialidadId,
            // En módulo con scope, la FK queda fijada al área.
            bloquearEspecialidad: scope != ClinicScope.todas,
            presionArterialInicial: pa,
            frecuenciaCardiacaInicial: fc,
            temperaturaInicial: temp,
            pesoInicial: peso,
            alturaInicial: alt,
            quejaPrincipalInicial: queja ?? cita.motivo,
          ),
        ),
      ),
    );
  }

  /// Scope efectivo: constructor o argumentos de ruta (login temporal).
  ClinicScope _scopeDe(BuildContext context) {
    if (widget.scopeInicial != ClinicScope.todas) return widget.scopeInicial;
    return ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
  }

  void _irConScope(String ruta, ClinicScope scope) {
    Navigator.pushNamed(
      context,
      ruta,
      arguments: scope == ClinicScope.todas ? null : {'scope': scope.key},
    );
  }

  Widget _metricCard({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 20, color: color),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final organization = ref.watch(developmentRoleProvider) == null
        ? ref.watch(organizationContextProvider)
        : null;
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final scope = _scopeDe(context);
    final espLista = especialidadesAsync.valueOrNull ?? const [];
    final scopeId = scopeEspecialidadId(espLista, scope);
    final titulo = switch (scope) {
      ClinicScope.ginecologia => 'Módulo Clínico Ginecología',
      ClinicScope.emergencia => 'Módulo Clínico Emergencia',
      ClinicScope.todas => 'Módulo Clínico',
    };
    // Emergencia no maneja citas: atención por ingreso directo.
    final sinCitas = scope == ClinicScope.emergencia;

    return Scaffold(
      appBar: CustomAppBar(title: titulo, role: UserRole.CLINIC),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(appointmentsProvider.notifier).refresh();
          await ref.read(patientsProvider.notifier).refresh();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppTheme.pagePadding,
          children: [
            if (organization?.medico == true && organization!.clinicaDisponible)
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
                  builder: (_) => OrganizationFormsScreen(
                    empresaId: organization.empresaId,
                    sucursalId: organization.sucursalId,
                  ),
                )),
                icon: const Icon(Icons.edit_document),
                label: const Text('Formularios de mis especialidades'),
              ),
            // Botones de acción rápida. Emergencia no tiene citas:
            // solo ingreso directo.
            if (sinCitas) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.error,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  minimumSize: const Size(double.infinity, 0),
                ),
                onPressed: () => _irConScope(RouteNames.EMERGENCY, scope),
                icon: const Icon(Icons.emergency_rounded, size: 20),
                label: const Text(
                  'Ingreso Emergencia',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => _irConScope(RouteNames.EMERGENCY, scope),
                      icon: const Icon(Icons.emergency_rounded, size: 20),
                      label: const Text(
                        'Ingreso Emergencia',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () =>
                          _irConScope(RouteNames.APPOINTMENTS, scope),
                      icon: const Icon(Icons.calendar_month_rounded, size: 20),
                      label: const Text(
                        'Agenda de Citas',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),

            // Banner del módulo con scope (temporal): indica el área filtrada
            // por FK y permite salir al módulo general.
            if (scope != ClinicScope.todas) ...[
              Card(
                color: scope == ClinicScope.emergencia
                    ? AppTheme.errorSoft
                    : AppTheme.primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      Icon(
                        scope == ClinicScope.emergencia
                            ? Icons.emergency_rounded
                            : Icons.pregnant_woman_rounded,
                        color: scope == ClinicScope.emergencia
                            ? AppTheme.error
                            : AppTheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              scopeId == null
                                  ? 'Resolviendo especialidad…'
                                  : sinCitas
                                  ? 'Atención por ingreso directo, sin citas. Solo pacientes y consultas de esta área.'
                                  : 'Filtrado por especialidad. Solo pacientes, citas y consultas de esta área.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushNamedAndRemoveUntil(
                          context,
                          RouteNames.CLINIC_HOME,
                          (r) => false,
                        ),
                        child: const Text('Ver todo'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
            const SizedBox(height: 12),

            // Métricas y sala de espera (solo módulos con citas).
            // Emergencia atiende por ingreso directo: se omite la agenda.
            if (sinCitas) ...[
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Center(
                    child: Text(
                      'Emergencia no maneja citas.\nUsa "Ingreso Emergencia" para el triaje y la atención directa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ),
              ),
            ] else ...[
              citasAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => const SizedBox.shrink(),
                data: (citas) {
                  final citasScope = scopeId == null
                      ? citas
                      : citas
                            .where((c) => c.especialidadId == scopeId)
                            .toList();
                  final citasHoy = citasScope
                      .where((c) => _isSameDay(c.fechaCita, _today()))
                      .toList();
                  final pendientes = citasHoy
                      .where((c) => c.estado == 'pendiente')
                      .length;
                  final enTriaje = citasHoy
                      .where((c) => c.estado == 'triaje')
                      .length;
                  final enAtencion = citasHoy
                      .where((c) => c.estado == 'en_atencion')
                      .length;
                  final atendidas = citasHoy
                      .where((c) => c.estado == 'atendida')
                      .length;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth < 600 ? 2 : 4;
                          final width =
                              (constraints.maxWidth - (columns - 1) * 8) /
                              columns;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children:
                                [
                                      _metricCard(
                                        title: 'Pendientes',
                                        value: '$pendientes',
                                        color: AppTheme.pending,
                                        icon: Icons.hourglass_top_rounded,
                                      ),
                                      _metricCard(
                                        title: 'En Triaje',
                                        value: '$enTriaje',
                                        color: AppTheme.info,
                                        icon: Icons.monitor_heart_outlined,
                                      ),
                                      _metricCard(
                                        title: 'En Consulta',
                                        value: '$enAtencion',
                                        color: AppTheme.brandPurple,
                                        icon: Icons.medical_services_outlined,
                                      ),
                                      _metricCard(
                                        title: 'Atendidas',
                                        value: '$atendidas',
                                        color: AppTheme.success,
                                        icon: Icons.check_circle_outline,
                                      ),
                                    ]
                                    .map(
                                      (card) =>
                                          SizedBox(width: width, child: card),
                                    )
                                    .toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 20),

                      // Sala de Espera / Citas de hoy
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [
                          const Text(
                            'Sala de espera y citas de hoy',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                _irConScope(RouteNames.APPOINTMENTS, scope),
                            child: const Text('Ver calendario'),
                          ),
                        ],
                      ),
                      if (citasHoy.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24.0),
                            child: Center(
                              child: Text(
                                'Sin citas programadas para hoy.\nUsa "Ingreso Emergencia" o "Agenda de Citas".',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            ),
                          ),
                        )
                      else
                        patientsAsync.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, _) =>
                              Text('Error al cargar pacientes: $e'),
                          data: (patients) {
                            final pMap = {for (final p in patients) p.id: p};
                            final espMap = {
                              for (final e
                                  in especialidadesAsync.valueOrNull ?? [])
                                e.id: e.nombre,
                            };

                            return Column(
                              children: citasHoy.map((cita) {
                                final paciente = pMap[cita.patientId];
                                return AppointmentCard(
                                  appointment: cita,
                                  patientName: paciente?.nombre,
                                  especialidadNombre:
                                      espMap[cita.especialidadId],
                                  onRegistrarTriaje: paciente == null
                                      ? null
                                      : () => _iniciarTriajeModal(
                                          cita,
                                          paciente,
                                          scope,
                                        ),
                                  onIniciarConsulta: paciente == null
                                      ? null
                                      : () => _abrirConsulta(
                                          cita: cita,
                                          paciente: paciente,
                                          scope: scope,
                                        ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                    ],
                  );
                },
              ),
            ],

            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 8),

            // Accesos directos a módulos de soporte
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primarySoft,
                foregroundColor: AppTheme.primary,
                child: Icon(Icons.people_alt_rounded),
              ),
              title: const Text('Directorio de Pacientes'),
              subtitle: const Text('Expedientes, historiales y antecedentes'),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () => _irConScope(RouteNames.PATIENTS_LIST, scope),
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primarySoft,
                foregroundColor: AppTheme.primary,
                child: Icon(Icons.person_add_alt_1_rounded),
              ),
              title: const Text('Registrar Nuevo Paciente'),
              subtitle: const Text('Alta de expediente clínico'),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () => Navigator.pushNamed(context, RouteNames.ADD_PATIENT),
            ),
          ],
        ),
      ),
    );
  }
}
