/// ═════════════════════════════════════════════
/// FILE: appointment_card.dart
/// PURPOSE: Tarjeta visual para citas médicas (fecha, hora y motivo)
/// STATUS: READY
/// NEXT PHASE: Agenda del día y navegación al paciente en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../models/appointment_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar citas médicas
class AppointmentCard extends StatelessWidget {
  final Appointment appointment;
  final String? patientName;
  final VoidCallback? onTap;

  const AppointmentCard({
    super.key,
    required this.appointment,
    this.patientName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_available_outlined, size: 18, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Paciente: ${patientName ?? appointment.patientId}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Fecha: ${appointment.fecha.day}/${appointment.fecha.month}/${appointment.fecha.year}',
                  style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.schedule_rounded, size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Hora: ${appointment.hora}',
                  style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
              ],
            ),
            if (appointment.motivo != null && appointment.motivo!.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(height: 16, color: AppTheme.borderSubtle),
              Text(
                'Motivo: ${appointment.motivo}',
                style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
