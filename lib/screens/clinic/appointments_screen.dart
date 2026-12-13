/// ═════════════════════════════════════════════
/// FILE: appointments_screen.dart
/// PURPOSE: Agenda de citas médicas — Date Selector + Timeline
/// STATUS: READY
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/appointment_model.dart';
import '../../models/enums.dart';
import '../../models/especialidad_model.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/referral_repository.dart';
import '../../utils/app_logger.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/transfer_accept_dialog.dart';
import 'consulta_form_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class AppointmentsScreen extends ConsumerStatefulWidget {
  final ClinicScope scopeInicial;

  const AppointmentsScreen({super.key, this.scopeInicial = ClinicScope.todas});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  late DateTime _selectedDay;
  late DateTime _weekStart;
  bool _isSaving = false;
  String _errorMessage = '';
  final _pendingReferrals = <String>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _weekStart = _mondayOf(_selectedDay);
    AppLogger.log('APPOINTMENTS: Agenda inicializada');
  }

  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _mondayOf(DateTime d) {
    final weekday = d.weekday;
    return _normalize(d.subtract(Duration(days: weekday - 1)));
  }

  List<DateTime> get _weekDays =>
      List.generate(7, (i) => _weekStart.add(Duration(days: i)));

  void _prevWeek() =>
      setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7)));

  void _nextWeek() =>
      setState(() => _weekStart = _weekStart.add(const Duration(days: 7)));

  Map<DateTime, List<Appointment>> _eventsByDay(List<Appointment> citas) {
    final map = <DateTime, List<Appointment>>{};
    for (final cita in citas) {
      map.putIfAbsent(_normalize(cita.fechaCita), () => []).add(cita);
    }
    return map;
  }

  ClinicScope _scope() {
    if (widget.scopeInicial != ClinicScope.todas) return widget.scopeInicial;
    return ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
  }

  Future<void> _showNuevaCita() async {
    final scope = _scope();
    if (scope == ClinicScope.emergencia) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Emergencia no maneja citas. Usa "Ingreso Emergencia".',
            ),
          ),
        );
      }
      return;
    }
    final patients =
        ref.read(patientsProvider).valueOrNull ?? const <Patient>[];
    final especialidades =
        ref.read(especialidadesProvider).valueOrNull ?? const <Especialidad>[];

    if (patients.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Primero registra un paciente para asignarle la cita.'),
          ),
        );
      }
      return;
    }

    if (especialidades.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cargando especialidades médicas...')),
        );
      }
      return;
    }

    Patient? selectedPatient = patients.first;
    final scopeEspId = scopeEspecialidadId(especialidades, scope);
    Especialidad? selectedEspecialidad = scopeEspId == null
        ? especialidades.first
        : especialidades.firstWhere(
            (e) => e.id == scopeEspId,
            orElse: () => especialidades.first,
          );
    final bloqueada = scope != ClinicScope.todas && scopeEspId != null;
    DateTime fecha = _selectedDay;
    TimeOfDay hora = const TimeOfDay(hour: 9, minute: 0);
    final motivoCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickFecha() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: fecha,
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                helpText: 'Fecha de la cita',
              );
              if (picked != null) setDialogState(() => fecha = picked);
            }

            Future<void> pickHora() async {
              final picked = await showTimePicker(
                context: context,
                initialTime: hora,
                helpText: 'Hora de la cita',
              );
              if (picked != null) setDialogState(() => hora = picked);
            }

            return AlertDialog(
              title: const Text(
                'Nueva Cita Médica',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<Patient>(
                        initialValue: selectedPatient,
                        decoration: const InputDecoration(
                          labelText: 'Paciente *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: patients
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.nombre),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => selectedPatient = v!),
                        validator: (v) =>
                            v == null ? 'Selecciona un paciente' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<Especialidad>(
                        initialValue: selectedEspecialidad,
                        decoration: InputDecoration(
                          labelText: bloqueada
                              ? 'Especialidad (fijada por el módulo) *'
                              : 'Especialidad *',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: especialidades
                            .map(
                              (e) => DropdownMenuItem(
                                value: e,
                                child: Text(e.nombre),
                              ),
                            )
                            .toList(),
                        onChanged: bloqueada
                            ? null
                            : (v) => setDialogState(
                                () => selectedEspecialidad = v!,
                              ),
                        validator: (v) =>
                            v == null ? 'Selecciona una especialidad' : null,
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: pickFecha,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Fecha',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          child: Text(
                            '${fecha.day}/${fecha.month}/${fecha.year}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: pickHora,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Hora',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          child: Text(
                            '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: motivoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de consulta',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(context, true);
                    }
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Agendar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok != true ||
        selectedPatient == null ||
        selectedEspecialidad == null ||
        !mounted) {
      return;
    }

    await _guardarCita(
      patientId: selectedPatient!.id,
      especialidadId: selectedEspecialidad!.id,
      fecha: fecha,
      hora: hora,
      motivo: motivoCtrl.text.trim(),
    );
  }

  Future<void> _guardarCita({
    required String patientId,
    required String especialidadId,
    required DateTime fecha,
    required TimeOfDay hora,
    required String motivo,
  }) async {
    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });
    try {
      final cita = Appointment(
        id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
        patientId: patientId,
        especialidadId: especialidadId,
        fechaCita: _normalize(fecha),
        horaCita:
            '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}:00',
        motivo: motivo.isEmpty ? null : motivo,
        estado: 'pendiente',
      );
      await ref.read(appointmentsProvider.notifier).addAppointment(cita);
      // Navigate to the saved appointment's day
      if (mounted) {
        setState(() {
          _selectedDay = _normalize(fecha);
          _weekStart = _mondayOf(_selectedDay);
        });
      }
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo crear la cita: $e');
      AppLogger.error('ERROR_ADD_APPOINTMENT', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
          title: Text(
            'Triaje: ${paciente.nombre}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Registra la llegada del paciente y sus signos vitales de triaje.',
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
                    labelText: 'Queja / Síntomas principales',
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
              label: const Text('Registrar Triaje'),
            ),
          ],
        );
      },
    );

    if (result == true && mounted) {
      await ref
          .read(appointmentsProvider.notifier)
          .cambiarEstado(
            cita.id,
            'triaje',
            descripcionAudit:
                'Triaje registrado para paciente ${paciente.nombre}. PA: ${paCtrl.text}',
          );

      // Solo el médico puede iniciar la consulta directamente desde el triaje.
      final org = ref.read(organizationContextProvider);
      final esMedico = org?.medico == true || org?.administrador == true;

      if (esMedico && mounted) {
        final atenderAhora = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Triaje Completado'),
            content: Text(
              '¿Deseas iniciar la consulta médica de "${paciente.nombre}" en este momento?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Dejar en sala de espera'),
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

  Future<void> _confirmarAtendida(Appointment cita, Patient paciente) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Confirmar cita finalizada?'),
        content: Text(
          'La consulta de "${paciente.nombre}" ha concluido.',
        ),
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

    final scope = _scope();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultaFormScreen(
          params: ConsultaFormParams(
            patient: paciente,
            citaOrigen: cita,
            isEmergencia: false,
            especialidadIdInicial: cita.especialidadId,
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

  // ─────────────────────────────────────
  // TRASPASOS
  // ─────────────────────────────────────

  // action: 'aceptar' | 'ocupado' | 'rechazar' | 'cancelar'
  Future<void> _respondReferral(
    Map<String, dynamic> row,
    String action,
  ) async {
    final id = row['consulta_id'] as String;
    if (_pendingReferrals.contains(id)) return;
    final originalContext = ref.read(organizationContextProvider);
    final repository = ref.read(referralRepositoryProvider);
    setState(() => _pendingReferrals.add(id));
    try {
      Map<String, String>? slot;
      if (action == 'aceptar' || action == 'ocupado') {
        slot = await showDialog<Map<String, String>>(
          context: context,
          builder: (_) => TransferAcceptDialog(
            row: row,
            repository: repository,
            busyMode: action == 'ocupado',
          ),
        );
        if (slot == null) return;
      } else {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              action == 'cancelar'
                  ? '¿Cancelar solicitud?'
                  : '¿Denegar traspaso?',
            ),
            content: const Text(
              'La responsabilidad del paciente seguirá con el médico de origen. No se creará una cita.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  action == 'cancelar' ? 'Cancelar solicitud' : 'Denegar',
                ),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
      if (!mounted ||
          !identical(originalContext, ref.read(organizationContextProvider))) {
        return;
      }
      if (action == 'cancelar') {
        await repository.cancel(id);
      } else {
        await repository.respond(
          id,
          action != 'rechazar',
          date: slot?['fecha'],
          time: slot?['hora'],
        );
      }
      if (mounted &&
          identical(originalContext, ref.read(organizationContextProvider))) {
        ref.invalidate(referralsProvider);
        ref.invalidate(referredRecordProvider);
        ref.invalidate(patientsProvider);
        ref.invalidate(appointmentsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(switch (action) {
              'aceptar' => 'Traspaso confirmado: cita creada en tu agenda.',
              'ocupado' =>
                'Fecha alternativa propuesta: cita creada en tu agenda.',
              'cancelar' => 'Solicitud cancelada.',
              _ => 'Traspaso denegado.',
            }),
          ),
        );
      }
    } catch (error) {
      if (mounted &&
          identical(originalContext, ref.read(organizationContextProvider))) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo completar el traspaso: ${OrganizationRepository.describeError(error)}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingReferrals.remove(id));
    }
  }

  // ─────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final referrals = ref.watch(referralsProvider).valueOrNull ?? const [];
    final org = ref.watch(organizationContextProvider);
    final esAsistente = org != null && org.agenda && !org.medico;
    final scope = _scope();
    final espLista = especialidadesAsync.valueOrNull ?? const <Especialidad>[];
    final scopeId = scopeEspecialidadId(espLista, scope);
    final titulo = switch (scope) {
      ClinicScope.ginecologia => 'Agenda Ginecología',
      ClinicScope.emergencia => 'Agenda Emergencia',
      ClinicScope.todas => 'Agenda de Citas',
    };

    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.agenda,
      clinicalScope: scope,
      appBar: CustomAppBar(title: titulo, role: UserRole.CLINIC),
      floatingActionButton: scope == ClinicScope.emergencia
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.event_available_rounded),
              label: const Text('Nueva Cita'),
              onPressed: _isSaving ? null : _showNuevaCita,
            ),
      body: scope == ClinicScope.emergencia
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Emergencia no maneja citas.\nLa atención es por ingreso directo y triaje.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.colors(context).textSecondary,
                  ),
                ),
              ),
            )
          : citasAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: AppTheme.colors(context).error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Error al cargar la agenda:\n$e',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () =>
                            ref.read(appointmentsProvider.notifier).refresh(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (citas) {
                final citasScope = scopeId == null
                    ? citas
                    : citas
                          .where((c) => c.especialidadId == scopeId)
                          .toList();
                final events = _eventsByDay(citasScope);

                // Traspasos entrantes pendientes
                final incomingPending = referrals
                    .where(
                      (r) =>
                          r['recibida'] == true && r['estado'] == 'pendiente',
                    )
                    .toList();

                // Días con actividad = citas + fecha propuesta de traspasos
                final activeDays = {
                  ...events.keys,
                  for (final r in incomingPending) ...[
                    () {
                      final s = (r['destino'] as Map)['fecha_propuesta']
                          ?.toString();
                      if (s == null) return null;
                      final d = DateTime.tryParse(s);
                      return d == null ? null : _normalize(d);
                    }(),
                  ],
                }.whereType<DateTime>().toSet();

                // Items del día seleccionado
                final dayAppointments = List<Appointment>.from(
                  events[_selectedDay] ?? const <Appointment>[],
                );
                final dayReferrals = incomingPending.where((r) {
                  final s =
                      (r['destino'] as Map)['fecha_propuesta']?.toString();
                  if (s == null) return false;
                  final d = DateTime.tryParse(s);
                  return d != null && _normalize(d) == _selectedDay;
                }).toList();

                // Merged timeline, ordenado por hora
                final timelineItems = <_TimelineItem>[
                  ...dayAppointments.map(_AppItem.new),
                  ...dayReferrals.map(_TransferItem.new),
                ]..sort((a, b) => a.sortTime.compareTo(b.sortTime));

                final patientsById = {
                  for (final p
                      in patientsAsync.valueOrNull ?? const <Patient>[])
                    p.id: p,
                };
                final espById = {
                  for (final e
                      in especialidadesAsync.valueOrNull ??
                          const <Especialidad>[])
                    e.id: e.nombre,
                };

                return Column(
                  children: [
                    _DateSelectorHeader(
                      selectedDay: _selectedDay,
                      weekStart: _weekStart,
                      weekDays: _weekDays,
                      activeDays: activeDays,
                      onDaySelected: (day) => setState(() {
                        _selectedDay = day;
                        _weekStart = _mondayOf(day);
                      }),
                      onPrevWeek: _prevWeek,
                      onNextWeek: _nextWeek,
                    ),
                    if (_errorMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Text(
                          _errorMessage,
                          style: TextStyle(
                            color: AppTheme.colors(context).error,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    Divider(
                      height: 1,
                      color: AppTheme.colors(context).borderSubtle,
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () async {
                          ref.read(appointmentsProvider.notifier).refresh();
                          ref.invalidate(referralsProvider);
                        },
                        child: _buildTimeline(
                          timelineItems,
                          patientsById,
                          espById,
                          esAsistente: esAsistente,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildTimeline(
    List<_TimelineItem> items,
    Map<String, Patient> patientsById,
    Map<String, String> espById, {
    required bool esAsistente,
  }) {
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_available_outlined,
                  size: 48,
                  color: AppTheme.colors(context).textMuted,
                ),
                const SizedBox(height: 12),
                Text(
                  'Sin citas ni solicitudes para este día',
                  style: TextStyle(
                    color: AppTheme.colors(context).textSecondary,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Usa el botón "Nueva Cita" para agendar.',
                  style: TextStyle(
                    color: AppTheme.colors(context).textMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final horaDisplay = item.sortTime.length >= 5
            ? item.sortTime.substring(0, 5)
            : '--:--';

        // Dot color depends on item type
        final dotColor = switch (item) {
          _AppItem(:final cita) => _statusColor(context, cita.estado),
          _TransferItem() => Colors.amber.shade700,
        };

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Columna de tiempo
              SizedBox(
                width: 60,
                child: Padding(
                  padding: const EdgeInsets.only(top: 20, left: 12),
                  child: Text(
                    horaDisplay,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                ),
              ),
              // Línea de tiempo + indicador
              Column(
                children: [
                  Container(
                    width: 1,
                    height: 20,
                    color: AppTheme.colors(context).borderSubtle,
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dotColor,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 1,
                      color: AppTheme.colors(context).borderSubtle,
                    ),
                  ),
                ],
              ),
              // Contenido
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, right: 16, bottom: 4),
                  child: switch (item) {
                    _AppItem(:final cita) => () {
                        final paciente = patientsById[cita.patientId];
                        return AppointmentCard(
                          appointment: cita,
                          patientName: paciente?.nombre,
                          especialidadNombre: espById[cita.especialidadId],
                          patientPhone: esAsistente
                              ? (paciente?.telefono?.isNotEmpty == true
                                  ? paciente!.telefono
                                  : null)
                              : null,
                          onRegistrarTriaje: paciente == null
                              ? null
                              : () => _iniciarTriajeModal(cita, paciente),
                          onIniciarConsulta: esAsistente || paciente == null
                              ? null
                              : () =>
                                    _abrirConsulta(cita: cita, paciente: paciente),
                          onConfirmarAtendida: !esAsistente || paciente == null
                              ? null
                              : () => _confirmarAtendida(cita, paciente),
                          onCancelar: cita.estado == 'pendiente'
                              ? () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('¿Cancelar Cita?'),
                                      content: const Text(
                                        'La cita pasará a estado cancelada.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('No'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                AppTheme.colors(context).error,
                                          ),
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Cancelar Cita'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    await ref
                                        .read(appointmentsProvider.notifier)
                                        .cambiarEstado(
                                          cita.id,
                                          'cancelada',
                                          descripcionAudit:
                                              'Cita de paciente ${paciente?.nombre ?? cita.patientId} cancelada',
                                        );
                                  }
                                }
                              : null,
                        );
                      }(),
                    _TransferItem(:final row) =>
                      _TransferTimelineCard(
                        row: row,
                        busy: _pendingReferrals.contains(
                          row['consulta_id'] as String,
                        ),
                        onRespond: esAsistente
                            ? (action) => _respondReferral(row, action)
                            : null,
                      ),
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _statusColor(BuildContext context, String estado) {
    switch (estado) {
      case 'triaje':
        return AppTheme.colors(context).info;
      case 'en_atencion':
        return AppTheme.colors(context).brandPurple;
      case 'atendida':
        return AppTheme.colors(context).success;
      case 'cancelada':
        return AppTheme.colors(context).error;
      default:
        return AppTheme.colors(context).pending;
    }
  }
}

// ─────────────────────────────────────
// Timeline item types
// ─────────────────────────────────────

sealed class _TimelineItem {
  String get sortTime;
}

class _AppItem extends _TimelineItem {
  final Appointment cita;
  _AppItem(this.cita);
  @override
  String get sortTime => cita.horaCita;
}

class _TransferItem extends _TimelineItem {
  final Map<String, dynamic> row;
  _TransferItem(this.row);
  @override
  String get sortTime =>
      (row['destino'] as Map)['hora_propuesta']?.toString() ?? '00:00:00';
}

// ─────────────────────────────────────
// Transfer card for the timeline
// ─────────────────────────────────────

(String?, String) _parseMotivo(String? raw) {
  if (raw == null || raw.isEmpty) return (null, '—');
  for (final level in ['alta', 'media', 'baja']) {
    final prefix = 'Urgencia: $level. ';
    if (raw.startsWith(prefix)) return (level, raw.substring(prefix.length));
  }
  return (null, raw);
}

Color _urgenciaColor(String level) => switch (level) {
      'alta' => Colors.red,
      'media' => Colors.amber,
      _ => Colors.green,
    };

class _TransferTimelineCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final bool busy;
  final void Function(String action)? onRespond;

  const _TransferTimelineCard({
    required this.row,
    required this.busy,
    this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    final destination = Map<String, dynamic>.from(row['destino'] as Map);
    final origin = Map<String, dynamic>.from(row['origen'] as Map);
    final pacienteNombre =
        row['paciente_nombre']?.toString() ?? 'Paciente sin nombre';
    final expediente = row['numero_expediente']?.toString() ?? '—';
    final (urgencia, textoMotivo) =
        _parseMotivo(destination['motivo']?.toString());
    final remitente =
        origin['medico']?.toString() ??
        origin['clinica']?.toString() ??
        '—';

    return Card(
      color: Colors.amber.shade50.withValues(alpha: 0.6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.amber.shade300, width: 1),
      ),
      elevation: 0,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nombre del paciente — destacado
            Text(
              pacienteNombre,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 2),
            // Subtítulo: origen del traspaso
            Row(
              children: [
                const Icon(
                  Icons.swap_horiz_rounded,
                  size: 13,
                  color: Colors.amber,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Traspaso de $remitente',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Exp. $expediente',
              style: const TextStyle(fontSize: 12),
            ),
            if (urgencia != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 13,
                    color: _urgenciaColor(urgencia),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Urgencia: ${urgencia[0].toUpperCase()}${urgencia.substring(1)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _urgenciaColor(urgencia),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 2),
            Text(
              textoMotivo,
              style: const TextStyle(fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (onRespond != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: busy ? null : () => onRespond!('aceptar'),
                    child: const Text('Confirmar'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: busy ? null : () => onRespond!('ocupado'),
                    icon: const Icon(Icons.event_busy_outlined, size: 14),
                    label: const Text('Ocupado'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(fontSize: 12),
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: busy ? null : () => onRespond!('rechazar'),
                    child: const Text('Denegar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────
// Date Selector Header Widget
// ─────────────────────────────────────

class _DateSelectorHeader extends StatelessWidget {
  const _DateSelectorHeader({
    required this.selectedDay,
    required this.weekStart,
    required this.weekDays,
    required this.activeDays,
    required this.onDaySelected,
    required this.onPrevWeek,
    required this.onNextWeek,
  });

  final DateTime selectedDay;
  final DateTime weekStart;
  final List<DateTime> weekDays;
  final Set<DateTime> activeDays;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;

  static const _weekdayAbbr = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  static const _months = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ];

  String get _monthLabel {
    final end = weekDays.last;
    if (weekStart.month == end.month) {
      return '${_months[weekStart.month - 1]} ${weekStart.year}';
    }
    if (weekStart.year == end.year) {
      return '${_months[weekStart.month - 1]} – ${_months[end.month - 1]} ${end.year}';
    }
    return '${_months[weekStart.month - 1]} ${weekStart.year} – ${_months[end.month - 1]} ${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Mes + año + navegación de semana
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: onPrevWeek,
                visualDensity: VisualDensity.compact,
                tooltip: 'Semana anterior',
              ),
              Expanded(
                child: Text(
                  _monthLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: onNextWeek,
                visualDensity: VisualDensity.compact,
                tooltip: 'Semana siguiente',
              ),
            ],
          ),
          const SizedBox(height: 2),
          // Días de la semana
          Row(
            children: weekDays.map((day) {
              final isSelected = day == selectedDay;
              final isToday = day == todayNorm;
              final hasEvents = activeDays.contains(day);
              final dotColor = isSelected
                  ? Colors.white.withValues(alpha: 0.9)
                  : colors.secondary;

              return Expanded(
                child: GestureDetector(
                  onTap: () => onDaySelected(day),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Abreviatura del día
                      Text(
                        _weekdayAbbr[day.weekday - 1],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? colors.primary
                              : colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Círculo del número
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? colors.primary
                              : isToday
                              ? colors.primarySoft
                              : Colors.transparent,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isSelected || isToday
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                            color: isSelected
                                ? Colors.white
                                : isToday
                                ? colors.primary
                                : colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Indicador de actividad
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasEvents ? dotColor : Colors.transparent,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
