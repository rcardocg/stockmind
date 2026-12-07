import 'package:flutter/material.dart';

import '../repositories/appointment_repository.dart';
import '../repositories/organization_repository.dart';

/// Queries occupation only. A proposed time never reserves a slot.
class ReferralAgendaSection extends StatefulWidget {
  const ReferralAgendaSection({
    super.key,
    required this.onChanged,
    this.repository,
    this.requireTime = false,
  });

  final ValueChanged<Map<String, dynamic>?> onChanged;
  final AppointmentRepository? repository;
  final bool requireTime;

  @override
  State<ReferralAgendaSection> createState() => _ReferralAgendaSectionState();
}

class _ReferralAgendaSectionState extends State<ReferralAgendaSection>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  late final repo = widget.repository ?? AppointmentRepository();
  Map<String, dynamic>? directory, occupation;
  String? clinic, specialty, doctor;
  DateTime date = DateTime.now();
  TimeOfDay? proposedTime;
  String reason = '', error = '', urgency = 'media';
  bool loadingDirectory = true, loadingOccupation = false;
  int request = 0;

  List<Map<String, dynamic>> rows(String name) =>
      List<Map<String, dynamic>>.from(directory?[name] as List? ?? []);
  String get dateText => date.toIso8601String().split('T').first;
  String? get timeText => proposedTime == null
      ? null
      : '${proposedTime!.hour.toString().padLeft(2, '0')}:${proposedTime!.minute.toString().padLeft(2, '0')}:00';
  bool get occupiedStart =>
      timeText != null &&
      (occupation?['ocupaciones'] as List? ?? []).any(
        (entry) => entry['hora_cita'] == timeText,
      );

  @override
  void initState() {
    super.initState();
    _loadDirectory();
  }

  void _emit() {
    widget.onChanged(
      occupation == null ||
              loadingOccupation ||
              occupiedStart ||
              (widget.requireTime && proposedTime == null) ||
              reason.trim().isEmpty
          ? null
          : {
              'sucursal_id': clinic,
              'especialidad_id': specialty,
              'medico_usuario_id': doctor,
              'fecha_propuesta': dateText,
              'hora_propuesta': timeText,
              'motivo': 'Urgencia: $urgency. ${reason.trim()}',
            },
    );
  }

  void _reset() {
    request++;
    occupation = null;
    loadingOccupation = false;
    error = '';
    _emit();
  }

  Future<void> _loadDirectory() async {
    setState(() {
      loadingDirectory = true;
      error = '';
    });
    try {
      final result = await repo.getReferralDirectory();
      if (!mounted) return;
      setState(() => directory = result);
    } catch (e) {
      if (mounted) {
        setState(() => error = OrganizationRepository.describeError(e));
      }
    } finally {
      if (mounted) setState(() => loadingDirectory = false);
    }
  }

  Future<void> _loadOccupation() async {
    if (clinic == null || specialty == null || doctor == null) return;
    final currentRequest = ++request;
    setState(() {
      loadingOccupation = true;
      occupation = null;
      error = '';
    });
    _emit();
    try {
      final result = await repo.getReceiverOccupation(
        clinicId: clinic!,
        specialtyId: specialty!,
        doctorId: doctor!,
        date: dateText,
      );
      if (!mounted || currentRequest != request) return;
      if (result['disponibilidad'] != 'sin_confirmar') {
        throw StateError('No se pudo comprobar el estado de disponibilidad.');
      }
      setState(() => occupation = result);
    } catch (e) {
      if (mounted && currentRequest == request) {
        setState(() => error = OrganizationRepository.describeError(e));
      }
    } finally {
      if (mounted && currentRequest == request) {
        setState(() => loadingOccupation = false);
        _emit();
      }
    }
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> changed,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: options.entries
        .map(
          (entry) => DropdownMenuItem(
            value: entry.key,
            child: Text(entry.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: loadingDirectory ? null : changed,
    validator: (value) => value == null ? 'Seleccione $label' : null,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final receivers = rows('medicos');
    final specialtyIds = receivers
        .where((m) => m['sucursal_id'] == clinic)
        .map((m) => m['especialidad_id'])
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Referencia dentro del hospital',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(
          widget.requireTime
              ? 'Solicitud de traspaso. El origen conserva la atención hasta que el receptor acepte y confirme su cita.'
              : 'Consulte la ocupación antes de proponer una fecha. Esta referencia no reserva una cita ni transfiere la atención.',
        ),
        if (loadingDirectory || loadingOccupation)
          const LinearProgressIndicator(),
        if (error.isNotEmpty) Text(error),
        if (directory == null && !loadingDirectory)
          TextButton(
            onPressed: _loadDirectory,
            child: const Text('Reintentar cargar receptores'),
          ),
        if (directory != null) ...[
          if (receivers.isEmpty)
            const Text(
              'No hay médicos receptores autorizados en este hospital.',
            ),
          const SizedBox(height: 12),
          _select(
            'Clínica / área receptora',
            clinic,
            {for (final c in rows('clinicas')) c['id']: c['nombre']},
            (value) => setState(() {
              clinic = value;
              specialty = null;
              doctor = null;
              _reset();
            }),
          ),
          const SizedBox(height: 12),
          _select(
            'Especialidad receptora',
            specialty,
            {
              for (final s in rows(
                'especialidades',
              ).where((s) => specialtyIds.contains(s['id'])))
                s['id']: s['nombre'],
            },
            (value) => setState(() {
              specialty = value;
              doctor = null;
              _reset();
            }),
          ),
          const SizedBox(height: 12),
          _select(
            'Médico receptor',
            doctor,
            {
              for (final m in receivers.where(
                (m) =>
                    m['sucursal_id'] == clinic &&
                    m['especialidad_id'] == specialty,
              ))
                m['id']: m['email'],
            },
            (value) {
              setState(() {
                doctor = value;
                _reset();
              });
              _loadOccupation();
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text('Fecha propuesta: $dateText'),
            onPressed: () async {
              final today = DateUtils.dateOnly(DateTime.now());
              final selected = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: today,
                lastDate: today.add(const Duration(days: 730)),
              );
              if (selected == null || !mounted) return;
              setState(() {
                date = selected;
                _reset();
              });
              await _loadOccupation();
            },
          ),
          if (doctor != null)
            OutlinedButton(
              onPressed: loadingOccupation ? null : _loadOccupation,
              child: const Text('Actualizar ocupación'),
            ),
          if (occupation != null) ...[
            const Text(
              'Disponibilidad sin confirmar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Text(
              'No hay jornada ni duración registradas. La ausencia de citas no confirma que el médico esté disponible. Las horas corresponden al horario local registrado por el hospital.',
            ),
            if ((occupation!['ocupaciones'] as List).isEmpty)
              const Text('Sin citas activas registradas para esta fecha.'),
            for (final entry in occupation!['ocupaciones'] as List)
              Text(
                'Inicio ocupado: ${entry['hora_cita'] ?? 'Hora no registrada'} · ${entry['estado']} · fin desconocido',
              ),
          ],
          TextButton(
            onPressed: () async {
              final selected = await showTimePicker(
                context: context,
                initialTime: proposedTime ?? TimeOfDay.now(),
              );
              if (selected == null || !mounted) return;
              setState(() => proposedTime = selected);
              _emit();
            },
            child: Text(
              timeText == null
                  ? widget.requireTime
                        ? 'Proponer hora * (sin confirmar)'
                        : 'Proponer hora (opcional, sin confirmar)'
                  : 'Hora propuesta: $timeText · sin confirmar',
            ),
          ),
          if (proposedTime != null)
            TextButton(
              onPressed: () {
                setState(() => proposedTime = null);
                _emit();
              },
              child: const Text('Quitar hora propuesta'),
            ),
          if (occupiedStart)
            const Text(
              'La hora de inicio ya está ocupada. Proponga otra hora o consulte otra fecha.',
            ),
          const SizedBox(height: 12),
          const Text(
            'Urgencia',
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
          ),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'alta', label: Text('Alta')),
              ButtonSegment(value: 'media', label: Text('Media')),
              ButtonSegment(value: 'baja', label: Text('Baja')),
            ],
            selected: {urgency},
            onSelectionChanged: (s) {
              setState(() => urgency = s.first);
              _emit();
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            maxLines: 2,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Motivo de referencia *',
            ),
            onChanged: (value) {
              reason = value;
              _emit();
            },
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Indique el motivo de referencia'
                : null,
          ),
          FormField<bool>(
            validator: (_) => occupation == null || loadingOccupation
                ? 'Consulte la ocupación del receptor antes de guardar'
                : widget.requireTime && proposedTime == null
                ? 'Indique una hora para solicitar el traspaso'
                : occupiedStart
                ? 'La hora de inicio propuesta está ocupada'
                : null,
            builder: (state) => state.hasError
                ? Text(
                    state.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }
}
