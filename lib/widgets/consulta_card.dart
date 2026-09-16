/// ═════════════════════════════════════════════
/// FILE: consulta_card.dart
/// PURPOSE: Tarjeta visual para consultas obstétricas (datos del control prenatal)
/// STATUS: READY
/// NEXT PHASE: Exploración física y síntomas expandibles en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../models/consulta_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar consultas de un paciente.
class ConsultaCard extends StatelessWidget {
  final Consulta consulta;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const ConsultaCard({
    super.key,
    required this.consulta,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final gpaFormat = [
      consulta.g,
      consulta.p,
      consulta.a,
      consulta.c,
    ].where((v) => v != null && v.isNotEmpty).join('/');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF0D9488).withOpacity(0.1),
          foregroundColor: const Color(0xFF0D9488),
          child: const Icon(Icons.medical_information_rounded),
        ),
        title: Text(
          'Consulta · ${consulta.fechaConsulta.day}/${consulta.fechaConsulta.month}/${consulta.fechaConsulta.year}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            if (gpaFormat.isNotEmpty)
              Text('G/P/A/C: $gpaFormat',
                  style: const TextStyle(fontSize: 13)),
            if (consulta.peso != null && consulta.peso!.isNotEmpty)
              Text('Peso: ${consulta.peso} kg',
                  style: const TextStyle(fontSize: 13)),
            if (consulta.diagnostico != null && consulta.diagnostico!.isNotEmpty)
              Text('Dx: ${consulta.diagnostico}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          ],
        ),
        trailing: onDelete != null
            ? IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFE11D48)),
                onPressed: onDelete,
                tooltip: 'Eliminar consulta',
              )
            : const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
      ),
    );
  }
}