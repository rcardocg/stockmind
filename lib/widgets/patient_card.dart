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

  const PatientCard({super.key, required this.patient, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(color: AppTheme.colors(context).borderSubtle),
      ),
      child: MergeSemantics(
        child: Semantics(
          button: onTap != null,
          onTapHint: onTap != null ? 'Abrir expediente' : null,
          child: ListTile(
            onTap: onTap,
            focusColor: AppTheme.colors(context).primarySoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              backgroundColor: AppTheme.colors(context).primarySoft,
              foregroundColor: AppTheme.colors(context).primary,
              child: Icon(Icons.person_rounded),
            ),
            title: Text(
              patient.nombre,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  'Exp: ${patient.numeroExpediente} • Tel: ${patient.telefono ?? '—'}',
                ),
                const SizedBox(height: 2),
                Text(
                  patient.email ?? 'Sin correo registrado',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.colors(context).textSecondary,
                  ),
                ),
              ],
            ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.colors(context).textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
