/// ═════════════════════════════════════════════
/// FILE: appointment_card.dart
/// PURPOSE: Tarjeta visual para citas médicas con estados de atención interactivos
/// STATUS: READY
/// NEXT PHASE: Vinculación con llamador de sala de espera
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../models/appointment_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar citas médicas con acciones de ciclo de vida.
class AppointmentCard extends StatelessWidget {
  final Appointment appointment;
  final String? patientName;
  final String? especialidadNombre;
  final VoidCallback? onTap;
  final VoidCallback? onRegistrarTriaje;
  final VoidCallback? onIniciarConsulta;
  final VoidCallback? onCancelar;

  const AppointmentCard({
    super.key,
    required this.appointment,
    this.patientName,
    this.especialidadNombre,
    this.onTap,
    this.onRegistrarTriaje,
    this.onIniciarConsulta,
    this.onCancelar,
  });

  Color _statusColor(String estado) {
    switch (estado) {
      case 'triaje':
        return AppTheme.info;
      case 'en_atencion':
        return AppTheme.brandPurple;
      case 'atendida':
        return AppTheme.success;
      case 'cancelada':
        return AppTheme.error;
      case 'pendiente':
      default:
        return AppTheme.pending;
    }
  }

  String _statusLabel(String estado) {
    switch (estado) {
      case 'triaje':
        return 'En Triaje';
      case 'en_atencion':
        return 'En Atención';
      case 'atendida':
        return 'Atendida';
      case 'cancelada':
        return 'Cancelada';
      case 'pendiente':
      default:
        return 'Programada';
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(appointment.estado);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: appointment.isEnAtencion
              ? AppTheme.brandPurple
              : AppTheme.borderSubtle,
          width: appointment.isEnAtencion ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Encabezado con estado y horario
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 18, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            patientName ?? 'Paciente: ${appointment.patientId}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      _statusLabel(appointment.estado),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Datos de fecha, hora y especialidad
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 15, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    '${appointment.fechaCita.day}/${appointment.fechaCita.month}/${appointment.fechaCita.year}',
                    style: const TextStyle(
                        fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(width: 14),
                  const Icon(Icons.schedule_rounded,
                      size: 15, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    appointment.horaCita.length >= 5
                        ? appointment.horaCita.substring(0, 5)
                        : appointment.horaCita,
                    style: const TextStyle(
                        fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  if (especialidadNombre != null) ...[
                    const SizedBox(width: 14),
                    const Icon(Icons.medical_services_outlined,
                        size: 15, color: AppTheme.textSecondary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        especialidadNombre!,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ],
              ),
              if (appointment.motivo != null &&
                  appointment.motivo!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Motivo: ${appointment.motivo}',
                  style: const TextStyle(
                      fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
              if (appointment.consultaId != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        size: 14, color: AppTheme.success),
                    const SizedBox(width: 4),
                    Text(
                      'Consulta vinculada: #${appointment.consultaId!.substring(0, 8)}',
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.success),
                    ),
                  ],
                ),
              ],
              // Botones de acción según el ciclo de vida
              if (appointment.estado != 'atendida' &&
                  appointment.estado != 'cancelada') ...[
                const Divider(height: 20, color: AppTheme.borderSubtle),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onCancelar != null)
                      TextButton(
                        onPressed: onCancelar,
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.textMuted,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Cancelar',
                            style: TextStyle(fontSize: 12)),
                      ),
                    const Spacer(),
                    if (appointment.estado == 'pendiente' &&
                        onRegistrarTriaje != null)
                      FilledButton.tonalIcon(
                        onPressed: onRegistrarTriaje,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.monitor_heart_outlined, size: 16),
                        label: const Text('Llegó / Triaje',
                            style: TextStyle(fontSize: 12)),
                      ),
                    if ((appointment.estado == 'triaje' ||
                            appointment.estado == 'en_atencion' ||
                            appointment.estado == 'pendiente') &&
                        onIniciarConsulta != null) ...[
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: onIniciarConsulta,
                        style: FilledButton.styleFrom(
                          backgroundColor: appointment.estado == 'en_atencion'
                              ? AppTheme.brandPurple
                              : AppTheme.primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.medical_information_rounded,
                            size: 16),
                        label: Text(
                          appointment.estado == 'en_atencion'
                              ? 'Continuar Consulta'
                              : 'Atender Consulta',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
