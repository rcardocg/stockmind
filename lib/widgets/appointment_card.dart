/// ═════════════════════════════════════════════
/// FILE: appointment_card.dart
/// PURPOSE: Tarjeta visual para citas médicas con estados de atención interactivos
/// STATUS: READY
/// NEXT PHASE: Vinculación con llamador de sala de espera
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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
  final String? patientPhone;
  final VoidCallback? onTap;
  final VoidCallback? onRegistrarTriaje;
  final VoidCallback? onIniciarConsulta;
  final VoidCallback? onConfirmarAtendida;
  final VoidCallback? onCancelar;

  const AppointmentCard({
    super.key,
    required this.appointment,
    this.patientName,
    this.especialidadNombre,
    this.patientPhone,
    this.onTap,
    this.onRegistrarTriaje,
    this.onIniciarConsulta,
    this.onConfirmarAtendida,
    this.onCancelar,
  });

  static String _cleanPhone(String phone) =>
      phone.replaceAll(RegExp(r'[^\d+]'), '');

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
      case 'pendiente':
      default:
        return AppTheme.colors(context).pending;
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
    final statusColor = _statusColor(context, appointment.estado);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(
          color: appointment.isEnAtencion
              ? AppTheme.colors(context).brandPurple
              : AppTheme.colors(context).borderSubtle,
          width: appointment.isEnAtencion ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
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
                        Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: AppTheme.colors(context).primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            patientName ?? 'Paciente: ${appointment.patientId}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (patientPhone != null &&
                            patientPhone!.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'WhatsApp: $patientPhone',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                final clean = _cleanPhone(patientPhone!);
                                launchUrl(
                                  Uri.parse('https://wa.me/$clean'),
                                  mode: LaunchMode.externalApplication,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.chat_rounded,
                                  size: 18,
                                  color: const Color(0xFF25D366),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withOpacity(0.4)),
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
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppTheme.colors(context).textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${appointment.fechaCita.day}/${appointment.fechaCita.month}/${appointment.fechaCita.year}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppTheme.colors(context).textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    appointment.horaCita.length >= 5
                        ? appointment.horaCita.substring(0, 5)
                        : appointment.horaCita,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  if (especialidadNombre != null) ...[
                    const SizedBox(width: 14),
                    Icon(
                      Icons.medical_services_outlined,
                      size: 15,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      especialidadNombre!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.colors(context).textSecondary,
                      ),
                    ),
                  ],
                  if (appointment.sucursalNombre != null) ...[
                    const SizedBox(width: 14),
                    Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      appointment.sucursalNombre!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.colors(context).textSecondary,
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
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
              if (appointment.consultaId != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 14,
                      color: AppTheme.colors(context).success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Consulta vinculada: #${appointment.consultaId!.substring(0, 8)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.colors(context).success,
                      ),
                    ),
                  ],
                ),
              ],
              // Botones de acción según el ciclo de vida
              if (appointment.estado != 'atendida' &&
                  appointment.estado != 'cancelada') ...[
                Divider(
                  height: 20,
                  color: AppTheme.colors(context).borderSubtle,
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onCancelar != null)
                      TextButton(
                        onPressed: onCancelar,
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.colors(context).textMuted,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text('Cancelar', style: TextStyle(fontSize: 12)),
                      ),
                    if (appointment.estado == 'pendiente' &&
                        onRegistrarTriaje != null)
                      FilledButton.tonalIcon(
                        onPressed: onRegistrarTriaje,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: Icon(Icons.monitor_heart_outlined, size: 16),
                        label: Text(
                          'Llegó / Triaje',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    if ((appointment.estado == 'triaje' ||
                            appointment.estado == 'en_atencion' ||
                            appointment.estado == 'pendiente') &&
                        onIniciarConsulta != null) ...[
                      FilledButton.icon(
                        onPressed: onIniciarConsulta,
                        style: FilledButton.styleFrom(
                          backgroundColor: appointment.estado == 'en_atencion'
                              ? AppTheme.colors(context).brandPurple
                              : AppTheme.colors(context).primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: Icon(Icons.medical_information_rounded, size: 16),
                        label: Text(
                          appointment.estado == 'en_atencion'
                              ? 'Continuar Consulta'
                              : 'Atender Consulta',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    if (appointment.estado == 'en_atencion' &&
                        onConfirmarAtendida != null)
                      FilledButton.icon(
                        onPressed: onConfirmarAtendida,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.colors(context).success,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.check_circle_rounded, size: 16),
                        label: const Text(
                          'Consulta Finalizada',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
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
