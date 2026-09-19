/// ═════════════════════════════════════════════
/// FILE: patient_card.dart
/// PURPOSE: Tarjeta reutilizable para visualizar información básica de un paciente
/// STATUS: READY
/// NEXT PHASE: Acceso a expediente completo desde la tarjeta en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../models/patient_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar pacientes en el módulo clínico
class PatientCard extends StatelessWidget {
  final Patient patient;
  final VoidCallback? onTap;

  const PatientCard({
    super.key,
    required this.patient,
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
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primarySoft,
          foregroundColor: AppTheme.primary,
          child: const Icon(Icons.person_rounded),
        ),
        title: Text(
          patient.nombre,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('Exp: ${patient.numeroExpediente} • Tel: ${patient.telefono ?? '—'}'),
            const SizedBox(height: 2),
            Text(
              patient.email ?? 'Sin correo registrado',
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
      ),
    );
  }
}
