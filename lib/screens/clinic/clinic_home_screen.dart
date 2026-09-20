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
import '../../models/patient_model.dart';
import '../../navigation/route_names.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/custom_app_bar.dart';
import 'consulta_form_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class ClinicHomeScreen extends ConsumerStatefulWidget {
  const ClinicHomeScreen({super.key});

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

  Future<void> _iniciarTriajeModal(Appointment cita, Patient paciente) async {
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
          title: Text('Triaje: ${paciente.nombre}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
                            labelText: 'P. Arterial', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fcCtrl,
                        decoration: const InputDecoration(
                            labelText: 'FC (lpm)', isDense: true),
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
                            labelText: 'Temp (°C)', isDense: true),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: pesoCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Peso (kg)', isDense: true),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
      await ref.read(appointmentsProvider.notifier).cambiarEstado(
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
                'El paciente "${paciente.nombre}" está listo. ¿Deseas iniciar la consulta médica ahora?'),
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
    String? pa,
    int? fc,
    double? temp,
    double? peso,
    double? alt,
    String? queja,
  }) {
    // Marcamos la cita como 'en_atencion' si aún estaba pendiente o en triaje
    if (cita.estado != 'en_atencion') {
      ref.read(appointmentsProvider.notifier).cambiarEstado(
            cita.id,
            'en_atencion',
            descripcionAudit: 'Médico inició consulta para paciente ${paciente.nombre}',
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

  Widget _metricCard({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Módulo Clínico',
        role: UserRole.CLINIC,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(appointmentsProvider.notifier).refresh();
          await ref.read(patientsProvider.notifier).refresh();
        },
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Botones de acción rápida en fila destacada
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.error,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () =>
                        Navigator.pushNamed(context, RouteNames.EMERGENCY),
                    icon: const Icon(Icons.emergency_rounded, size: 20),
                    label: const Text('Ingreso Emergencia',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () =>
                        Navigator.pushNamed(context, RouteNames.APPOINTMENTS),
                    icon: const Icon(Icons.calendar_month_rounded, size: 20),
                    label: const Text('Agenda de Citas',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Métricas de atención de hoy
            citasAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => const SizedBox.shrink(),
              data: (citas) {
                final citasHoy =
                    citas.where((c) => _isSameDay(c.fechaCita, _today())).toList();
                final pendientes =
                    citasHoy.where((c) => c.estado == 'pendiente').length;
                final enTriaje =
                    citasHoy.where((c) => c.estado == 'triaje').length;
                final enAtencion =
                    citasHoy.where((c) => c.estado == 'en_atencion').length;
                final atendidas =
                    citasHoy.where((c) => c.estado == 'atendida').length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _metricCard(
                          title: 'Pendientes',
                          value: '$pendientes',
                          color: AppTheme.pending,
                          icon: Icons.hourglass_top_rounded,
                        ),
                        const SizedBox(width: 8),
                        _metricCard(
                          title: 'En Triaje',
                          value: '$enTriaje',
                          color: AppTheme.info,
                          icon: Icons.monitor_heart_outlined,
                        ),
                        const SizedBox(width: 8),
                        _metricCard(
                          title: 'En Consulta',
                          value: '$enAtencion',
                          color: AppTheme.brandPurple,
                          icon: Icons.medical_services_outlined,
                        ),
                        const SizedBox(width: 8),
                        _metricCard(
                          title: 'Atendidas',
                          value: '$atendidas',
                          color: AppTheme.success,
                          icon: Icons.check_circle_outline,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Sala de Espera / Citas de hoy
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Sala de Espera y Citas de Hoy',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pushNamed(
                              context, RouteNames.APPOINTMENTS),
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
                        loading: () => const Center(
                            child: CircularProgressIndicator()),
                        error: (e, _) => Text('Error al cargar pacientes: $e'),
                        data: (patients) {
                          final pMap = {for (final p in patients) p.id: p};
                          final espMap = {
                            for (final e in especialidadesAsync.valueOrNull ?? [])
                              e.id: e.nombre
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
                                    : () => _iniciarTriajeModal(cita, paciente),
                                onIniciarConsulta: paciente == null
                                    ? null
                                    : () => _abrirConsulta(
                                          cita: cita,
                                          paciente: paciente,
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
              onTap: () =>
                  Navigator.pushNamed(context, RouteNames.PATIENTS_LIST),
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
              onTap: () =>
                  Navigator.pushNamed(context, RouteNames.ADD_PATIENT),
            ),
          ],
        ),
      ),
    );
  }
}
