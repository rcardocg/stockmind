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

  // action: 'aceptar' | 'ocupado' | 'rechazar' | 'cancelar'
  Future<void> _respond(Map<String, dynamic> row, String action) async {
    final id = row['consulta_id'] as String;
    if (_pending.contains(id)) return;
    final originalContext = ref.read(organizationContextProvider);
    final repository = ref.read(referralRepositoryProvider);
    setState(() => _pending.add(id));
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
          builder: (context) => AlertDialog(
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
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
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
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(referralsProvider.future),
          child: ListView(
            padding: AppTheme.pagePadding,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Traspasos',
                      style: AppTheme.styles(context).sectionTitle,
                    ),
                  ),
                  IconButton(
                    onPressed: () => ref.invalidate(referralsProvider),
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Actualizar',
                  ),
                ],
              ),
              Text(
                'El origen conserva la responsabilidad mientras la solicitud está pendiente.',
                style: AppTheme.styles(context).supportingText,
              ),
              const SizedBox(height: 16),
              ...referrals.when(
                loading: () => [
                  const Center(child: CircularProgressIndicator()),
                ],
                error: (error, _) => [
                  _ErrorState(
                    message: OrganizationRepository.describeError(error),
                    onRetry: () => ref.invalidate(referralsProvider),
                  ),
                ],
                data: (rows) => rows.isEmpty
                    ? [const _EmptyState()]
                    : rows.map((row) => _ReferralCard(
                          row: row,
                          busy: _pending.contains(row['consulta_id']),
                          onRespond: (action) => _respond(row, action),
                        )).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
// Helpers de urgencia
// ─────────────────────────────────────────

/// Extrae (nivel, texto) del formato "Urgencia: alta. <texto>".
/// Si el motivo no tiene ese prefijo (registro antiguo) devuelve (null, raw).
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

// ─────────────────────────────────────────
// Card de traspaso
// ─────────────────────────────────────────

class _ReferralCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final bool busy;
  final void Function(String action) onRespond;

  const _ReferralCard({
    required this.row,
    required this.busy,
    required this.onRespond,
  });

  static const _statusColor = {
    'pendiente': Colors.amber,
    'aceptada': Colors.green,
    'rechazada': Colors.red,
    'cancelada': Colors.red,
  };

  Color _dot(String estado) =>
      _statusColor[estado] ?? Colors.grey;

  String _estadoLabel(String estado) => switch (estado) {
        'pendiente' => 'Pendiente',
        'aceptada' => 'Confirmada',
        'rechazada' => 'Denegada',
        'cancelada' => 'Cancelada',
        _ => estado,
      };

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final incoming = row['recibida'] == true;
    final estado = row['estado'] as String;
    final origin = Map<String, dynamic>.from(row['origen'] as Map);
    final destination = Map<String, dynamic>.from(row['destino'] as Map);
    final pacienteNombre =
        row['paciente_nombre']?.toString() ?? 'Paciente sin nombre';
    final expediente = row['numero_expediente']?.toString() ?? '—';
    final (urgencia, textoMotivo) =
        _parseMotivo(destination['motivo']?.toString());
    final fechaPropuesta =
        destination['fecha_propuesta']?.toString() ?? 'Sin fecha';
    final fechaConfirmada = row['fecha_confirmada']?.toString();
    final horaConfirmada = row['hora_confirmada']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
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
              const SizedBox(height: 4),
              // Dirección + estado
              Row(
                children: [
                  Icon(
                    incoming
                        ? Icons.call_received_rounded
                        : Icons.call_made_rounded,
                    size: 15,
                    color: incoming ? colors.primary : colors.secondary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      incoming
                          ? 'De: ${origin['medico'] ?? origin['clinica'] ?? '—'}'
                          : 'Para: ${destination['medico_email'] ?? destination['sucursal_nombre'] ?? '—'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(
                    label: _estadoLabel(estado),
                    color: _dot(estado),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Expediente + fecha solicitud
              _InfoRow(
                icon: Icons.folder_outlined,
                text: 'Exp. $expediente',
              ),
              _InfoRow(
                icon: Icons.calendar_today_outlined,
                text: 'Solicitud: $fechaPropuesta',
              ),
              // Urgencia (solo si está en el formato nuevo)
              if (urgencia != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: _urgenciaColor(urgencia),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Urgencia: ',
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                      _StatusBadge(
                        label: urgencia[0].toUpperCase() +
                            urgencia.substring(1),
                        color: _urgenciaColor(urgencia),
                      ),
                    ],
                  ),
                ),
              _InfoRow(
                icon: Icons.notes_outlined,
                text: 'Motivo: $textoMotivo',
              ),
              if (fechaConfirmada != null) ...[
                const SizedBox(height: 4),
                _InfoRow(
                  icon: Icons.check_circle_outline,
                  text:
                      'Cita: $fechaConfirmada ${horaConfirmada != null ? '· $horaConfirmada' : ''}',
                  color: Colors.green,
                ),
              ],
              if (row['motivo_cancelacion'] != null) ...[
                const SizedBox(height: 4),
                _InfoRow(
                  icon: Icons.info_outline,
                  text: row['motivo_cancelacion'] as String,
                  color: Colors.red,
                ),
              ],
              const SizedBox(height: 12),
              // Acciones
              _Actions(
                incoming: incoming,
                estado: estado,
                busy: busy,
                patientId: row['paciente_id'] as String,
                onRespond: onRespond,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _InfoRow({required this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: c),
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final bool incoming;
  final String estado;
  final bool busy;
  final String patientId;
  final void Function(String) onRespond;

  const _Actions({
    required this.incoming,
    required this.estado,
    required this.busy,
    required this.patientId,
    required this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    if (estado == 'aceptada') {
      return OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ReferredRecordScreen(patientId: patientId),
          ),
        ),
        icon: const Icon(Icons.folder_shared_outlined, size: 18),
        label: const Text('Abrir expediente'),
      );
    }

    if (estado != 'pendiente') return const SizedBox.shrink();

    if (!incoming) {
      return OutlinedButton(
        onPressed: busy ? null : () => onRespond('cancelar'),
        child: const Text('Cancelar solicitud'),
      );
    }

    // Incoming + pending → Confirmar / Ocupado / Denegar
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton(
          onPressed: busy ? null : () => onRespond('aceptar'),
          child: const Text('Confirmar'),
        ),
        OutlinedButton.icon(
          onPressed: busy ? null : () => onRespond('ocupado'),
          icon: const Icon(Icons.event_busy_outlined, size: 16),
          label: const Text('Ocupado'),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: busy ? null : () => onRespond('rechazar'),
          child: const Text('Denegar'),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Guardando…', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────
// Estados vacío / error
// ─────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(
              Icons.swap_horiz_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 12),
            Text(
              'Sin solicitudes de traspaso',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.5),
                  ),
            ),
          ],
        ),
      );
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text('No se pudieron cargar los traspasos: $message'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      );
}

// ─────────────────────────────────────────
// Expediente por traspaso (pantalla existente, sin cambios de lógica)
// ─────────────────────────────────────────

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
      body: ConstrainedBox(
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
                        final originalContext =
                            ref.read(organizationContextProvider);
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
    );
  }
}
