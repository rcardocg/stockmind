/// FILE: staff_agenda_screen.dart
/// PURPOSE: Datos administrativos y agenda sin acceso a consultas.
/// STATUS: READY
library;

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../repositories/organization_repository.dart';
import '../clinic/add_patient_screen.dart';

class StaffAgendaScreen extends StatefulWidget {
  const StaffAgendaScreen({super.key});
  @override
  State<StaffAgendaScreen> createState() => _StaffAgendaScreenState();
}

class _StaffAgendaScreenState extends State<StaffAgendaScreen> {
  final repo = OrganizationRepository();
  List<Map<String, dynamic>> doctors = [],
      patients = [],
      assignments = [],
      specialties = [],
      appointments = [];
  String? doctor, patient, specialty;
  DateTime date = DateTime.now();
  TimeOfDay time = TimeOfDay.now();
  final reason = TextEditingController();
  String error = '';
  bool busy = true;
  OrganizationContext get ctx => OrganizationRepository.context;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      if (ctx.consultaOnly) {
        final data = Map<String, dynamic>.from(
          await repo.client.rpc(
            'agenda_clinica',
            params: {
              'p_empresa_id': ctx.empresaId,
              'p_sucursal_id': ctx.sucursalId,
            },
          ) as Map,
        );
        if (!mounted) return;
        setState(() {
          doctors = List<Map<String, dynamic>>.from(data['medicos'] as List);
          patients = List<Map<String, dynamic>>.from(data['pacientes'] as List);
          assignments = List<Map<String, dynamic>>.from(
            data['asignaciones'] as List,
          );
          specialties = List<Map<String, dynamic>>.from(
            data['especialidades'] as List,
          );
          appointments = List<Map<String, dynamic>>.from(data['citas'] as List);
          busy = false;
        });
        return;
      }
      final d = await repo.client.rpc(
        'directorio_medicos',
        params: {
          'p_empresa_id': ctx.empresaId,
          'p_sucursal_id': ctx.sucursalId,
        },
      );
      final p = await repo.client.rpc(
        'directorio_pacientes',
        params: {'p_empresa_id': ctx.empresaId},
      );
      final a = await repo.client
          .from('paciente_medicos')
          .select()
          .eq('empresa_id', ctx.empresaId)
          .eq('sucursal_id', ctx.sucursalId)
          .eq('is_active', true);
      List<Map<String, dynamic>> s = [];
      try {
        s = await repo.client
            .from('medico_especialidades')
            .select('medico_usuario_id,especialidad_id,especialidades(nombre)')
            .eq('empresa_id', ctx.empresaId)
            .eq('sucursal_id', ctx.sucursalId)
            .eq('is_active', true);
      } catch (_) {}
      // Administrators can manage assignments; only secretaries read the agenda.
      final c = ctx.rol == 'secretaria'
          ? await repo.client
                .from('citas')
                .select()
                .eq('empresa_id', ctx.empresaId)
                .eq('sucursal_id', ctx.sucursalId)
                .order('fecha_cita')
          : <Map<String, dynamic>>[];
      if (mounted)
        setState(() {
          doctors = List<Map<String, dynamic>>.from(d);
          patients = List<Map<String, dynamic>>.from(p);
          assignments = a;
          specialties = s;
          appointments = c;
          busy = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Widget select(
    String label,
    String? value,
    Map<String, String> values,
    void Function(String?) changed,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$value'),
    initialValue: values.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: values.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: changed,
  );
  @override
  Widget build(BuildContext context) => ApplicationScaffold(
    module: AppModule.organization,
    appBar: AppBar(
      title: const Text(
        'Registro y agenda administrativa',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
      child: ListView(
          padding: AppTheme.pagePadding,
          children: [
            Card(
              child: Padding(
                padding: AppTheme.sectionPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children:
                      [
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_month_rounded,
                                  color: AppTheme.colors(context).primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Registro administrativo',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (busy) const LinearProgressIndicator(),
                            if (error.isNotEmpty) Text(error),
                            select(
                              'Médico',
                              doctor,
                              {for (final d in doctors) d['id']: d['email']},
                              (v) => setState(() {
                                doctor = v;
                                patient = null;
                                specialty = null;
                              }),
                            ),
                            FilledButton(
                              onPressed: doctor == null
                                  ? null
                                  : () async {
                                      OrganizationRepository
                                              .registrationDoctor =
                                          doctor;
                                      try {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const AddPatientScreen(),
                                          ),
                                        );
                                      } finally {
                                        OrganizationRepository
                                                .registrationDoctor =
                                            null;
                                      }
                                      await load();
                                    },
                              child: const Text(
                                'Registrar paciente y asignarlo a este médico',
                              ),
                            ),
                            if (ctx.rol == 'secretaria') ...[
                              const Divider(),
                              Text(
                                'AGENDA',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.colors(context).textSecondary,
                                ),
                              ),
                              select('Paciente asignado', patient, {
                                for (final p in patients.where(
                                  (p) => assignments.any(
                                    (a) =>
                                        a['paciente_id'] == p['id'] &&
                                        a['medico_usuario_id'] == doctor,
                                  ),
                                ))
                                  p['id']:
                                      '${p['numero_expediente']} · ${p['nombre']}',
                              }, (v) => setState(() => patient = v)),
                              select('Especialidad', specialty, {
                                for (final s in specialties.where(
                                  (s) => s['medico_usuario_id'] == doctor,
                                ))
                                  s['especialidad_id']:
                                      s['especialidades']['nombre'],
                              }, (v) => setState(() => specialty = v)),
                              TextButton(
                                onPressed: () async {
                                  final v = await showDatePicker(
                                    context: context,
                                    initialDate: date,
                                    firstDate: DateTime.now().subtract(
                                      const Duration(days: 1),
                                    ),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 730),
                                    ),
                                  );
                                  if (v != null) setState(() => date = v);
                                },
                                child: Text(
                                  'Fecha: ${date.toIso8601String().split('T').first}',
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final v = await showTimePicker(
                                    context: context,
                                    initialTime: time,
                                  );
                                  if (v != null) setState(() => time = v);
                                },
                                child: Text('Hora: ${time.format(context)}'),
                              ),
                              TextField(
                                controller: reason,
                                decoration: const InputDecoration(
                                  labelText: 'Motivo administrativo',
                                ),
                              ),
                              FilledButton(
                                onPressed:
                                    busy ||
                                        doctor == null ||
                                        patient == null ||
                                        specialty == null
                                    ? null
                                    : () async {
                                        setState(() {
                                          busy = true;
                                          error = '';
                                        });
                                        try {
                                          await repo.client.from('citas').insert({
                                            'empresa_id': ctx.empresaId,
                                            'sucursal_id': ctx.sucursalId,
                                            'paciente_id': patient,
                                            'medico_usuario_id': doctor,
                                            'especialidad_id': specialty,
                                            'fecha_cita': date
                                                .toIso8601String()
                                                .split('T')
                                                .first,
                                            'hora_cita':
                                                '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                                            'motivo': reason.text.trim(),
                                          });
                                          await load();
                                        } catch (e) {
                                          if (mounted)
                                            setState(() {
                                              error = '$e';
                                              busy = false;
                                            });
                                        }
                                      },
                                child: const Text('Agendar'),
                              ),
                              for (final c in appointments)
                                ListTile(
                                  title: Text(
                                    '${c['fecha_cita']} ${c['hora_cita']}',
                                  ),
                                  subtitle: Text(
                                    '${patients.where((p) => p['id'] == c['paciente_id']).firstOrNull?['nombre'] ?? ''} · ${c['estado']}',
                                  ),
                                  trailing: c['estado'] == 'pendiente'
                                      ? TextButton(
                                          onPressed: () async {
                                            try {
                                              await repo.client
                                                  .from('citas')
                                                  .update({
                                                    'estado': 'cancelada',
                                                  })
                                                  .eq('id', c['id']);
                                              await load();
                                            } catch (e) {
                                              if (mounted)
                                                setState(() => error = '$e');
                                            }
                                          },
                                          child: const Text('Cancelar'),
                                        )
                                      : null,
                                ),
                            ],
                          ]
                          .map(
                            (child) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: child,
                            ),
                          )
                          .toList(),
                ),
              ),
            ),
          ],
        ),
      ),
  );
}
