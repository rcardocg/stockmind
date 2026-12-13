/// ═════════════════════════════════════════════
/// FILE: clinic_home_screen.dart
/// PURPOSE: Panel principal de atención clínica (Sala de espera, citas de hoy y emergencias)
/// STATUS: READY
/// NEXT PHASE: Métricas avanzadas de productividad médica en Fase 3
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/appointment_model.dart';
import '../../models/enums.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../navigation/route_names.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../repositories/organization_repository.dart';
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
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Registra la llegada y signos vitales preliminares antes de pasar al médico.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.colors(context).textSecondary,
                  ),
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
                          labelText: 'Peso (lb)',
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
              child: Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: Icon(Icons.check_rounded, size: 16),
              label: Text('Confirmar Triaje'),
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

      // Solo el médico puede iniciar la consulta directamente desde el triaje.
      final org = ref.read(organizationContextProvider);
      final esMedico = org?.medico == true || org?.administrador == true;

      if (esMedico && mounted) {
        final atenderAhora = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Triaje Registrado'),
            content: Text(
              'El paciente "${paciente.nombre}" está listo. ¿Deseas iniciar la consulta médica ahora?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Dejar en Espera'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Iniciar Consulta'),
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

  Future<void> _confirmarAtendida(Appointment cita, Patient paciente) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Confirmar cita finalizada?'),
        content: Text('La consulta de "${paciente.nombre}" ha concluido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref
          .read(appointmentsProvider.notifier)
          .cambiarEstado(
            cita.id,
            'atendida',
            descripcionAudit:
                'Cita finalizada confirmada por asistente para ${paciente.nombre}',
          );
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
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(color: AppTheme.colors(context).borderSubtle),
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
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.colors(context).textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final org = ref.watch(organizationContextProvider);
    final esAsistente = org != null && org.agenda && !org.medico;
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

    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.home,
      clinicalScope: scope,
      appBar: CustomAppBar(
        title: titulo,
        role: UserRole.CLINIC,
        automaticallyImplyLeading: false,
      ),
      body: ClinicalContent(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(appointmentsProvider.notifier).refresh();
            await ref.read(patientsProvider.notifier).refresh();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppTheme.pagePadding,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.colors(context).error,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => _irConScope(RouteNames.EMERGENCY, scope),
                icon: const Icon(Icons.emergency_rounded, size: 20),
                label: const Text('Ingreso Emergencia'),
              ),
              const SizedBox(height: 12),

              // Banner del módulo con scope (temporal): indica el área filtrada
              // por FK y permite salir al módulo general.
              if (scope != ClinicScope.todas) ...[
                Card(
                  color: scope == ClinicScope.emergencia
                      ? AppTheme.colors(context).errorSoft
                      : AppTheme.colors(context).primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      children: [
                        Icon(
                          scope == ClinicScope.emergencia
                              ? Icons.emergency_rounded
                              : Icons.pregnant_woman_rounded,
                          color: scope == ClinicScope.emergencia
                              ? AppTheme.colors(context).error
                              : AppTheme.colors(context).primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titulo,
                                style: TextStyle(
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
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.colors(context).textSecondary,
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
                          child: Text('Ver todo'),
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
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(
                      child: Text(
                        'Emergencia no maneja citas.\nUsa "Ingreso Emergencia" para el triaje y la atención directa.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.colors(context).textSecondary,
                        ),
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
                            final scale =
                                MediaQuery.textScalerOf(context).scale(16) / 16;
                            final columns =
                                (constraints.maxWidth / (180 * scale))
                                    .floor()
                                    .clamp(1, 4);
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
                                          color: AppTheme.colors(context)
                                              .pending,
                                          icon: Icons.hourglass_top_rounded,
                                        ),
                                        _metricCard(
                                          title: 'En Triaje',
                                          value: '$enTriaje',
                                          color: AppTheme.colors(context).info,
                                          icon: Icons.monitor_heart_outlined,
                                        ),
                                        _metricCard(
                                          title: 'En Consulta',
                                          value: '$enAtencion',
                                          color: AppTheme.colors(context)
                                              .brandPurple,
                                          icon: Icons.medical_services_outlined,
                                        ),
                                        _metricCard(
                                          title: 'Atendidas',
                                          value: '$atendidas',
                                          color: AppTheme.colors(context)
                                              .success,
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
                            Text(
                              'Sala de espera y citas de hoy',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _irConScope(RouteNames.APPOINTMENTS, scope),
                              child: Text('Ver calendario'),
                            ),
                          ],
                        ),
                        if (citasHoy.isEmpty)
                          Card(
                            child: Padding(
                              padding: EdgeInsets.all(24.0),
                              child: Center(
                                child: Text(
                                  'Sin citas programadas para hoy.\nUsa "Ingreso Emergencia" o "Agenda de Citas".',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.colors(context)
                                        .textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          patientsAsync.when(
                            loading: () =>
                                Center(child: CircularProgressIndicator()),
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
                                    onIniciarConsulta: esAsistente ||
                                            paciente == null
                                        ? null
                                        : () => _abrirConsulta(
                                            cita: cita,
                                            paciente: paciente,
                                            scope: scope,
                                          ),
                                    onConfirmarAtendida: !esAsistente ||
                                            paciente == null
                                        ? null
                                        : () => _confirmarAtendida(
                                            cita,
                                            paciente,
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
            ],
          ),
        ),
      ),
    );
  }
}
