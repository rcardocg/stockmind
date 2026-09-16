/// ═════════════════════════════════════════════
/// FILE: appointments_screen.dart
/// PURPOSE: Agenda de citas con calendario (table_calendar) y alta de nuevas citas
/// STATUS: READY
/// NEXT PHASE: Estado de asistencia y agenda del día en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../models/appointment_model.dart';
import '../../models/enums.dart';
import '../../models/patient_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/patient_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class AppointmentsScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: AppointmentsScreen
  /// PURPOSE: Agenda y gestión de citas de pacientes
  /// ROLE: CLINIC
  /// ─────────────────────────────────────
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  bool _isSaving = false;
  String _errorMessage = '';

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = DateTime.now();
    AppLogger.log('APPOINTMENTS: Agenda inicializada');
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

  Map<DateTime, List<Appointment>> _eventsByDay(List<Appointment> citas) {
    final map = <DateTime, List<Appointment>>{};
    for (final cita in citas) {
      map.putIfAbsent(_normalize(cita.fecha), () => []).add(cita);
    }
    return map;
  }

  List<Appointment> _forDay(DateTime day, Map<DateTime, List<Appointment>> events) =>
      events[_normalize(day)] ?? const [];

  Future<void> _showNuevaCita() async {
    final patients = ref.read(patientsProvider).valueOrNull ?? const <Patient>[];
    if (patients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Primero registra un paciente para asignarle la cita.')),
      );
      return;
    }

    Patient? selectedPatient = patients.first;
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
              title: const Text('Nueva Cita',
                  style: TextStyle(fontWeight: FontWeight.bold)),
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
                            isDense: true),
                        items: patients
                            .map((p) => DropdownMenuItem(
                                value: p, child: Text(p.nombre)))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => selectedPatient = v!),
                        validator: (v) =>
                            v == null ? 'Selecciona un paciente' : null,
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: pickFecha,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: 'Fecha',
                              border: OutlineInputBorder(),
                              isDense: true),
                          child: Text(
                              '${fecha.day}/${fecha.month}/${fecha.year}'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: pickHora,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: 'Hora',
                              border: OutlineInputBorder(),
                              isDense: true),
                          child: Text(
                              '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(fontSize: 15)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: motivoCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Motivo',
                            border: OutlineInputBorder(),
                            isDense: true),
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
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                  ),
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

    if (ok != true || selectedPatient == null || !mounted) return;
    await _guardarCita(
      patientId: selectedPatient!.id,
      fecha: fecha,
      hora: hora,
      motivo: motivoCtrl.text.trim(),
    );
  }

  Future<void> _guardarCita({
    required String patientId,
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
        fecha: _normalize(fecha),
        hora:
            '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}:00',
        motivo: motivo.isEmpty ? null : motivo,
      );
      await ref.read(appointmentsProvider.notifier).addAppointment(cita);
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo crear la cita: $e');
      AppLogger.error('ERROR_ADD_APPOINTMENT', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _patientName(Patient? patient) => patient?.nombre ?? 'Paciente sin nombre';

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    final citasAsync = ref.watch(appointmentsProvider);
    final patientsAsync = ref.watch(patientsProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Agenda de Citas',
        role: UserRole.CLINIC,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.event_available_rounded),
        label: const Text('Nueva Cita'),
        onPressed: _isSaving ? null : _showNuevaCita,
      ),
      body: citasAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error al cargar la agenda:\n$e',
                textAlign: TextAlign.center),
          ),
        ),
        data: (citas) {
          final events = _eventsByDay(citas);
          final dayEvents = _forDay(_selectedDay, events);
          final patientsById = {
            for (final p in patientsAsync.valueOrNull ?? const <Patient>[])
              p.id: p
          };

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(appointmentsProvider.notifier).refresh(),
            child: ListView(
              children: [
                TableCalendar<Appointment>(
                  firstDay: DateTime.now()
                      .subtract(const Duration(days: 30)),
                  lastDay: DateTime.now().add(const Duration(days: 365)),
                  focusedDay: _focusedDay,
                  selectedDayPredicate: (day) =>
                      isSameDay(day, _selectedDay),
                  eventLoader: (day) => events[_normalize(day)] ?? const [],
                  calendarFormat: CalendarFormat.month,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  headerStyle: const HeaderStyle(
                    titleCentered: true,
                    formatButtonVisible: false,
                    leftChevronIcon: Icon(Icons.chevron_left_rounded),
                    rightChevronIcon: Icon(Icons.chevron_right_rounded),
                  ),
                  calendarStyle: const CalendarStyle(
                    todayDecoration: BoxDecoration(
                      color: Color(0xFF0D9488),
                      shape: BoxShape.circle,
                    ),
                    selectedDecoration: BoxDecoration(
                      color: Color(0xFF0F172A),
                      shape: BoxShape.circle,
                    ),
                    markerDecoration: BoxDecoration(
                      color: Color(0xFF0D9488),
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
                const Divider(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.event_rounded,
                          size: 18, color: Color(0xFF0D9488)),
                      const SizedBox(width: 8),
                      Text(
                        'Citas del ${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year}'
                        ' (${dayEvents.length})',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_errorMessage,
                        style: const TextStyle(color: Colors.red, fontSize: 13)),
                  ),
                const SizedBox(height: 4),
                if (dayEvents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('Sin citas para este día.',
                          style: TextStyle(color: Color(0xFF64748B))),
                    ),
                  )
                else
                  ...dayEvents.map(
                    (cita) => AppointmentCard(
                      appointment: cita,
                      patientName: _patientName(patientsById[cita.patientId]),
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