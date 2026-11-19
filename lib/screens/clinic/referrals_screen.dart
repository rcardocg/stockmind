import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/consulta_model.dart';
import '../../models/appointment_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/patient_provider.dart';
import '../../models/patient_model.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/referral_repository.dart';
import '../../widgets/consulta_card.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/transfer_accept_dialog.dart';
import '../../widgets/transfer_context_card.dart';
import 'consulta_form_screen.dart';

class ReferralsScreen extends ConsumerStatefulWidget {
  const ReferralsScreen({super.key});

  @override
  ConsumerState<ReferralsScreen> createState() => _ReferralsScreenState();
}

class _ReferralsScreenState extends ConsumerState<ReferralsScreen> {
  final _pending = <String>{};

  Future<void> _respond(Map<String, dynamic> row, String action) async {
    final id = row['consulta_id'] as String;
    if (_pending.contains(id)) return;
    final originalContext = ref.read(organizationContextProvider);
    final repository = ref.read(referralRepositoryProvider);
    setState(() => _pending.add(id));
    try {
      Map<String, String>? slot;
      if (action == 'aceptar') {
        slot = await showDialog<Map<String, String>>(
          context: context,
          builder: (_) =>
              TransferAcceptDialog(row: row, repository: repository),
        );
        if (slot == null) return;
      } else {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              action == 'cancelar'
                  ? '¿Cancelar solicitud?'
                  : '¿Rechazar traspaso?',
            ),
            content: const Text(
              'La responsabilidad del paciente seguirá con el médico de origen. No se creará una cita.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  action == 'cancelar'
                      ? 'Cancelar solicitud'
                      : 'Rechazar traspaso',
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
          action == 'aceptar',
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
              'aceptar' => 'Traspaso aceptado: asignación y cita confirmadas.',
              'cancelar' => 'Solicitud cancelada.',
              _ => 'Traspaso rechazado.',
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
      if (mounted) setState(() => _pending.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final referrals = ref.watch(referralsProvider);
    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.transfers,
      appBar: const CustomAppBar(title: 'Buzón de traspasos'),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(referralsProvider.future),
            child: ListView(
              padding: AppTheme.pagePadding,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Recibidas y enviadas',
                      style: AppTheme.styles(context).sectionTitle,
                    ),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(referralsProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'El origen conserva la responsabilidad mientras la solicitud está pendiente. Al aceptar se comprueba de nuevo el inicio y se confirman asignación y cita.',
                  style: AppTheme.styles(context).supportingText,
                ),
                const SizedBox(height: 12),
                ...referrals.when(
                  loading: () => [
                    const Center(child: CircularProgressIndicator()),
                  ],
                  error: (error, _) => [
                    Text(
                      'No se pudieron cargar los traspasos: ${OrganizationRepository.describeError(error)}',
                    ),
                  ],
                  data: (rows) => rows.isEmpty
                      ? [
                          const Text(
                            'Sin solicitudes de traspaso recibidas ni enviadas.',
                          ),
                        ]
                      : rows.map((row) {
                          final incoming = row['recibida'] == true;
                          final state = row['estado'] as String;
                          final origin = Map<String, dynamic>.from(
                            row['origen'] as Map,
                          );
                          final destination = Map<String, dynamic>.from(
                            row['destino'] as Map,
                          );
                          final summary = Map<String, dynamic>.from(
                            row['resumen'] as Map,
                          );
                          final busy = _pending.contains(row['consulta_id']);
                          return Card(
                            child: Padding(
                              padding: AppTheme.sectionPadding,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solicitud de traspaso · PX: ${row['paciente_nombre']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    '${incoming ? 'Recibida' : 'Enviada'} · $state',
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Origen: ${origin['medico']} · ${origin['clinica']} · ${origin['especialidad']}',
                                  ),
                                  Text(
                                    'Consulta de origen: ${origin['fecha_consulta']}',
                                  ),
                                  Text(
                                    'Destino: ${destination['medico_email']} · ${destination['sucursal_nombre']} · ${destination['especialidad_nombre']}',
                                  ),
                                  Text('Motivo: ${destination['motivo']}'),
                                  Text(
                                    'Fecha: ${destination['fecha_propuesta'] ?? 'Sin fecha'} · ${destination['hora_propuesta'] ?? 'Elegir hora al aceptar'}',
                                  ),
                                  Text(
                                    'Expediente: ${row['numero_expediente'] ?? ''}',
                                  ),
                                  if (row['fecha_confirmada'] != null)
                                    Text(
                                      'Cita confirmada: ${row['fecha_confirmada']} · ${row['hora_confirmada']}',
                                    ),
                                  if (row['motivo_cancelacion'] != null)
                                    Text(row['motivo_cancelacion'] as String),
                                  if (summary['queja_principal'] != null)
                                    Text(
                                      'Motivo de consulta: ${summary['queja_principal']}',
                                    ),
                                  if (summary['diagnostico'] != null)
                                    Text(
                                      'Diagnóstico de origen: ${summary['diagnostico']}',
                                    ),
                                  if (summary['tratamiento'] != null)
                                    Text(
                                      'Tratamiento de origen: ${summary['tratamiento']}',
                                    ),
                                  if (row['respondida_en'] != null)
                                    Text('Respuesta: ${row['respondida_en']}'),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      if (incoming && state == 'pendiente') ...[
                                        FilledButton(
                                          onPressed: busy
                                              ? null
                                              : () => _respond(row, 'aceptar'),
                                          child: const Text('Aceptar'),
                                        ),
                                        OutlinedButton(
                                          onPressed: busy
                                              ? null
                                              : () => _respond(row, 'rechazar'),
                                          child: const Text('Rechazar'),
                                        ),
                                      ],
                                      if (!incoming && state == 'pendiente')
                                        OutlinedButton(
                                          onPressed: busy
                                              ? null
                                              : () => _respond(row, 'cancelar'),
                                          child: const Text(
                                            'Cancelar solicitud',
                                          ),
                                        ),
                                      if (state == 'aceptada')
                                        OutlinedButton.icon(
                                          onPressed: () => Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  ReferredRecordScreen(
                                                    patientId:
                                                        row['paciente_id']
                                                            as String,
                                                  ),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.folder_shared_outlined,
                                          ),
                                          label: const Text('Abrir expediente'),
                                        ),
                                      if (busy)
                                        const Text('Guardando respuesta…'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The existing patient and consultation rows are read; no copies are created.
class ReferredRecordScreen extends ConsumerWidget {
  final String patientId;
  const ReferredRecordScreen({super.key, required this.patientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(referredRecordProvider(patientId));
    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.transfers,
      appBar: const CustomAppBar(title: 'Expediente por traspaso'),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: record.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => ListView(
              padding: AppTheme.pagePadding,
              children: [
                Text(
                  'No se pudo abrir el expediente: ${OrganizationRepository.describeError(error)}',
                ),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(referredRecordProvider(patientId)),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
            data: (data) {
              final patient = Patient.fromJson(
                Map<String, dynamic>.from(data['paciente'] as Map),
              );
              final rows = (data['consultas'] as List).cast<Map>();
              final contact = data['contacto'] as Map?;
              final previous = data['contexto_previo'] as Map?;
              final appointment = data['cita_traspaso'] is Map
                  ? Appointment.fromJson(
                      Map<String, dynamic>.from(data['cita_traspaso'] as Map),
                    )
                  : null;
              return RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(referredRecordProvider(patientId).future),
                child: ListView(
                  padding: AppTheme.pagePadding,
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Text(
                      patient.nombre,
                      style: AppTheme.styles(context).sectionTitle,
                    ),
                    Text('Expediente: ${patient.numeroExpediente}'),
                    Text(
                      'Teléfono: ${patient.telefono ?? 'Sin teléfono'} · Correo: ${patient.email ?? 'Sin correo'}',
                    ),
                    if (patient.fechaNacimiento != null)
                      Text(
                        'Nacimiento: ${patient.fechaNacimiento!.toIso8601String().split('T').first}',
                      ),
                    if (patient.tipoSangre != null)
                      Text('Tipo de sangre: ${patient.tipoSangre}'),
                    if (contact != null)
                      Text(
                        'Contacto de emergencia: ${contact['nombre']} · ${contact['telefono']}',
                      ),
                    const SizedBox(height: 12),
                    Text(
                      'Historial del hospital. Las consultas conservan su autor, clínica y formulario original.',
                      style: AppTheme.styles(context).supportingText,
                    ),
                    const SizedBox(height: 12),
                    if (previous != null)
                      TransferContextCard(
                        data: Map<String, dynamic>.from(previous),
                      ),
                    if (data['puede_atender'] == true &&
                        appointment != null &&
                        !appointment.isAtendida &&
                        !appointment.isCancelada)
                      FilledButton.icon(
                        onPressed: () async {
                          final originalContext = ref.read(
                            organizationContextProvider,
                          );
                          final saved = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ConsultaFormScreen(
                                params: ConsultaFormParams(
                                  patient: patient,
                                  citaOrigen: appointment,
                                  especialidadIdInicial:
                                      appointment.especialidadId,
                                  bloquearEspecialidad: true,
                                  contextoPrevio: previous == null
                                      ? null
                                      : Map<String, dynamic>.from(previous),
                                ),
                              ),
                            ),
                          );
                          if (saved == true &&
                              context.mounted &&
                              identical(
                                originalContext,
                                ref.read(organizationContextProvider),
                              )) {
                            ref.invalidate(referredRecordProvider(patientId));
                            ref.invalidate(referralsProvider);
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Registrar mi atención'),
                      ),
                    const SizedBox(height: 12),
                    if (appointment?.isAtendida == true)
                      const Text('La atención de esta cita ya fue registrada.'),
                    if (appointment?.isCancelada == true)
                      const Text(
                        'La cita del traspaso está cancelada. Revisa la agenda antes de iniciar otra atención.',
                      ),
                    if (data['puede_atender'] != true)
                      const Text(
                        'Consulta del historial. La atención corresponde al médico responsable actual.',
                      ),
                    if (rows.isEmpty) const Text('Sin consultas registradas.'),
                    for (final row in rows) ...[
                      Text(
                        '${row['autor']} · ${row['clinica']} · ${row['especialidad']}',
                        style: AppTheme.styles(context).supportingText,
                      ),
                      if (row['contexto_previo'] is Map)
                        TransferContextCard(
                          data: Map<String, dynamic>.from(
                            row['contexto_previo'] as Map,
                          ),
                        ),
                      ConsultaCard(
                        consulta: Consulta.fromJson(
                          Map<String, dynamic>.from(row['consulta'] as Map),
                        ),
                        especialidadNombre: row['especialidad'] as String?,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
