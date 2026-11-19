/// ═════════════════════════════════════════════
/// FILE: appointments_screen.dart
/// PURPOSE: Agenda de citas médicas con calendario, selección de especialidad y ciclo de atención
/// STATUS: READY
/// NEXT PHASE: Notificaciones automáticas de recordatorio al paciente
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/appointment_model.dart';
import '../../models/enums.dart';
import '../../models/especialidad_model.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/custom_app_bar.dart';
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
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  bool _isSaving = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = DateTime.now();
    AppLogger.log('APPOINTMENTS: Agenda inicializada');
  }

  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

  Map<DateTime, List<Appointment>> _eventsByDay(List<Appointment> citas) {
    final map = <DateTime, List<Appointment>>{};
    for (final cita in citas) {
      map.putIfAbsent(_normalize(cita.fechaCita), () => []).add(cita);
    }
    return map;
  }

  List<Appointment> _forDay(
    DateTime day,
    Map<DateTime, List<Appointment>> events,
  ) => events[_normalize(day)] ?? const [];

  ClinicScope _scope() {
    if (widget.scopeInicial != ClinicScope.todas) return widget.scopeInicial;
    return ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
  }

  Future<void> _showNuevaCita() async {
    final scope = _scope();
    // Emergencia no maneja citas: toda atención es por ingreso directo.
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero registra un paciente para asignarle la cita.'),
        ),
      );
      return;
    }

    if (especialidades.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cargando especialidades médicas...')),
      );
      return;
    }

    Patient? selectedPatient = patients.first;
    // Con scope, la FK queda fijada al área (no se puede agendar fuera).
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
              title: Text(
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
                            style: TextStyle(fontSize: 15),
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
                  child: Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(context, true);
                    }
                  },
                  icon: Icon(Icons.add_rounded, size: 18),
                  label: Text('Agendar'),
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
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
              child: Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: Icon(Icons.check_rounded, size: 16),
              label: Text('Registrar Triaje'),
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

      if (mounted) {
        final atenderAhora = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Triaje Completado'),
            content: Text(
              '¿Deseas iniciar la consulta médica de "${paciente.nombre}" en este momento?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Dejar en sala de espera'),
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

  @override
  Widget build(BuildContext context) {
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);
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
              icon: Icon(Icons.event_available_rounded),
              label: Text('Nueva Cita'),
              onPressed: _isSaving ? null : _showNuevaCita,
            ),
      body: scope == ClinicScope.emergencia
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24),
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
              loading: () => Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Error al cargar la agenda:\n$e',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (citas) {
                final citasScope = scopeId == null
                    ? citas
                    : citas.where((c) => c.especialidadId == scopeId).toList();
                final events = _eventsByDay(citasScope);
                final dayEvents = _forDay(_selectedDay, events);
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

                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(appointmentsProvider.notifier).refresh(),
                  child: ClinicalContent(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: AppTheme.pagePadding,
                      children: [
                        AdaptiveClinicalPanels(
                          minPanelWidth: 480,
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: TableCalendar<Appointment>(
                                  firstDay: DateTime.now().subtract(
                                    const Duration(days: 30),
                                  ),
                                  lastDay: DateTime.now().add(
                                    const Duration(days: 365),
                                  ),
                                  focusedDay: _focusedDay,
                                  selectedDayPredicate: (day) =>
                                      isSameDay(day, _selectedDay),
                                  eventLoader: (day) =>
                                      events[_normalize(day)] ?? const [],
                                  calendarFormat: CalendarFormat.month,
                                  rowHeight:
                                      48 *
                                      (MediaQuery.textScalerOf(context)
                                                  .scale(14) /
                                              14)
                                          .clamp(1.0, 3.0),
                                  daysOfWeekHeight:
                                      24 *
                                      (MediaQuery.textScalerOf(context)
                                                  .scale(14) /
                                              14)
                                          .clamp(1.0, 3.0),
                                  startingDayOfWeek: StartingDayOfWeek.monday,
                                  headerStyle: const HeaderStyle(
                                    titleCentered: true,
                                    formatButtonVisible: false,
                                    leftChevronIcon: Icon(
                                      Icons.chevron_left_rounded,
                                    ),
                                    rightChevronIcon: Icon(
                                      Icons.chevron_right_rounded,
                                    ),
                                  ),
                                  daysOfWeekStyle: DaysOfWeekStyle(
                                    weekdayStyle: TextStyle(
                                      color: AppTheme.colors(context)
                                          .textSecondary,
                                    ),
                                    weekendStyle: TextStyle(
                                      color: AppTheme.colors(context)
                                          .textSecondary,
                                    ),
                                  ),
                                  calendarStyle: CalendarStyle(
                                    defaultTextStyle: TextStyle(
                                      color: AppTheme.colors(context)
                                          .textPrimary,
                                    ),
                                    weekendTextStyle: TextStyle(
                                      color: AppTheme.colors(context)
                                          .textSecondary,
                                    ),
                                    todayTextStyle: TextStyle(
                                      color: AppTheme.colors(context).secondary,
                                    ),
                                    selectedTextStyle: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                    ),
                                    todayDecoration: BoxDecoration(
                                      color: AppTheme.colors(context)
                                          .secondarySoft,
                                      shape: BoxShape.circle,
                                    ),
                                    selectedDecoration: BoxDecoration(
                                      color: AppTheme.colors(context).primary,
                                      shape: BoxShape.circle,
                                    ),
                                    markerDecoration: BoxDecoration(
                                      color: AppTheme.colors(context).secondary,
                                      shape: BoxShape.circle,
                                    ),
                                    outsideDaysVisible: false,
                                  ),
                                  onDaySelected: (selectedDay, focusedDay) {
                                    setState(() {
                                      _selectedDay = selectedDay;
                                      _focusedDay = focusedDay;
                                    });
                                  },
                                  onPageChanged: (focusedDay) =>
                                      setState(() => _focusedDay = focusedDay),
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.event_rounded,
                                        size: 18,
                                        color: AppTheme.colors(context).primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Citas del ${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year}'
                                          ' (${dayEvents.length})',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_errorMessage.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      _errorMessage,
                                      style: TextStyle(
                                        color: AppTheme.colors(context).error,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                if (dayEvents.isEmpty)
                                  Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Center(
                                      child: Text(
                                        'Sin citas para este día.',
                                        style: TextStyle(
                                          color: AppTheme.colors(context)
                                              .textSecondary,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  ...dayEvents.map((cita) {
                                    final paciente =
                                        patientsById[cita.patientId];
                                    return AppointmentCard(
                                      appointment: cita,
                                      patientName: paciente?.nombre,
                                      especialidadNombre:
                                          espById[cita.especialidadId],
                                      onRegistrarTriaje: paciente == null
                                          ? null
                                          : () => _iniciarTriajeModal(
                                              cita,
                                              paciente,
                                            ),
                                      onIniciarConsulta: paciente == null
                                          ? null
                                          : () => _abrirConsulta(
                                              cita: cita,
                                              paciente: paciente,
                                            ),
                                      onCancelar: cita.estado == 'pendiente'
                                          ? () async {
                                              final confirm = await showDialog<bool>(
                                                context: context,
                                                builder: (ctx) => AlertDialog(
                                                  title: Text(
                                                    '¿Cancelar Cita?',
                                                  ),
                                                  content: Text(
                                                    'La cita pasará a estado cancelada.',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            ctx,
                                                            false,
                                                          ),
                                                      child: Text('No'),
                                                    ),
                                                    FilledButton(
                                                      style:
                                                          FilledButton.styleFrom(
                                                            backgroundColor:
                                                                AppTheme.colors(
                                                                  context,
                                                                ).error,
                                                          ),
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            ctx,
                                                            true,
                                                          ),
                                                      child: Text(
                                                        'Cancelar Cita',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (confirm == true) {
                                                await ref
                                                    .read(
                                                      appointmentsProvider
                                                          .notifier,
                                                    )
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
                                  }),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
