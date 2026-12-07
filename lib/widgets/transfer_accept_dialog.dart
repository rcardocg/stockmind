import 'package:flutter/material.dart';

import '../repositories/organization_repository.dart';
import '../repositories/referral_repository.dart';

class TransferAcceptDialog extends StatefulWidget {
  final Map<String, dynamic> row;
  final ReferralRepository repository;
  /// true = "Ocupado" flow: starts at tomorrow, emphasizes choosing a free slot.
  final bool busyMode;
  const TransferAcceptDialog({
    super.key,
    required this.row,
    required this.repository,
    this.busyMode = false,
  });

  @override
  State<TransferAcceptDialog> createState() => _TransferAcceptDialogState();
}

class _TransferAcceptDialogState extends State<TransferAcceptDialog> {
  late DateTime date;
  TimeOfDay? time;
  List<dynamic>? occupation;
  String? error;
  bool loading = false;
  int request = 0;
  String get dateText => date.toIso8601String().split('T').first;
  String? get timeText => time == null
      ? null
      : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}:00';
  bool get occupied =>
      timeText != null &&
      (occupation ?? []).any(
        (row) =>
            row['hora_cita']?.toString().startsWith(
              timeText!.substring(0, 5),
            ) ==
            true,
      );

  @override
  void initState() {
    super.initState();
    final destination = widget.row['destino'] as Map;
    final today = DateUtils.dateOnly(DateTime.now());
    if (widget.busyMode) {
      // Start at tomorrow so the doctor picks an available slot
      date = today.add(const Duration(days: 1));
    } else {
      date =
          DateTime.tryParse(destination['fecha_propuesta']?.toString() ?? '') ??
          today;
      if (date.isBefore(today)) date = today;
      final parts = destination['hora_propuesta']?.toString().split(':');
      if (parts != null && parts.length >= 2) {
        time =
            TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      }
    }
    _load();
  }

  Future<void> _load() async {
    final generation = ++request;
    setState(() {
      loading = true;
      occupation = null;
      error = null;
    });
    try {
      final result = await widget.repository.occupation(
        widget.row['consulta_id'] as String,
        dateText,
      );
      if (result['ocupaciones'] is! List) {
        throw StateError('No se pudo verificar la ocupación.');
      }
      if ((result['ocupaciones'] as List).any(
        (row) => row['hora_cita'] == null,
      )) {
        throw StateError('La agenda contiene citas sin hora registrada.');
      }
      if (mounted && request == generation) {
        setState(() => occupation = result['ocupaciones'] as List);
      }
    } catch (e) {
      if (mounted && request == generation) {
        setState(() => error = OrganizationRepository.describeError(e));
      }
    } finally {
      if (mounted && request == generation) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.busyMode
          ? 'Proponer fecha alternativa'
          : 'Confirmar traspaso y crear cita',
    ),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.busyMode
                  ? 'No estás disponible en la fecha propuesta. Selecciona cuándo puedes atender al paciente. Se creará una cita en tu agenda.'
                  : 'Al aceptar asumirás la atención y se creará tu cita. El servidor comprobará de nuevo la hora antes de confirmar.',
            ),
            const Text(
              'Se comprueban inicios ocupados; no hay duración ni jornada registradas.',
            ),
            TextButton.icon(
              icon: const Icon(Icons.calendar_month),
              label: Text('Fecha: $dateText'),
              onPressed: () async {
                final today = DateUtils.dateOnly(DateTime.now());
                final chosen = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: today,
                  lastDate: today.add(const Duration(days: 730)),
                );
                if (chosen != null && mounted) {
                  setState(() => date = chosen);
                  await _load();
                }
              },
            ),
            TextButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(
                timeText == null
                    ? 'Elegir hora *'
                    : 'Hora: ${timeText!.substring(0, 5)}',
              ),
              onPressed: () async {
                final chosen = await showTimePicker(
                  context: context,
                  initialTime: time ?? TimeOfDay.now(),
                );
                if (chosen != null && mounted) setState(() => time = chosen);
              },
            ),
            if (loading) const LinearProgressIndicator(),
            if (error != null) Text('No se pudo comprobar la agenda: $error'),
            if (occupation != null) ...[
              if (occupation!.isEmpty)
                const Text('Sin inicios ocupados registrados para la fecha.'),
              for (final row in occupation!)
                Text('Inicio ocupado: ${row['hora_cita']}'),
            ],
            if (occupied)
              const Text(
                'El inicio está ocupado. Selecciona otra fecha u hora.',
              ),
            OutlinedButton(
              onPressed: loading ? null : _load,
              child: const Text('Actualizar ocupación'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: loading || occupation == null || time == null || occupied
            ? null
            : () => Navigator.pop(context, {
                'fecha': dateText,
                'hora': timeText!,
              }),
        child: Text(
          widget.busyMode ? 'Proponer esta fecha' : 'Confirmar traspaso',
        ),
      ),
    ],
  );
}
