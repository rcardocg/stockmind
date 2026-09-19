/// ═════════════════════════════════════════════
/// FILE: consulta_card.dart
/// PURPOSE: Tarjeta expandible de consulta obstétrica (datos completos del control prenatal)
/// STATUS: READY
/// NEXT PHASE: Exploración física y síntomas expandibles en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../models/consulta_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar consultas de un paciente.
/// Permite expandir la tarjeta para ver el detalle completo de la consulta
/// y acceder a las acciones de editar / eliminar por consulta.
class ConsultaCard extends StatefulWidget {
  final Consulta consulta;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ConsultaCard({
    super.key,
    required this.consulta,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<ConsultaCard> createState() => _ConsultaCardState();
}

class _ConsultaCardState extends State<ConsultaCard> {
  bool _expanded = false;

  void _toggleExpand() => setState(() => _expanded = !_expanded);

  String? _value(String? v) => (v == null || v.isEmpty) ? null : v;

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Widget _detailRow(String label, String? value) {
    final v = _value(value);
    if (v == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 12, color: AppTheme.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                  fontSize: 13, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final consulta = widget.consulta;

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
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: _toggleExpand,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: CircleAvatar(
              backgroundColor: AppTheme.primarySoft,
              foregroundColor: AppTheme.primary,
              child: const Icon(Icons.medical_information_rounded),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    'Consulta · ${_fmtDate(consulta.fechaConsulta)}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded,
                      color: AppTheme.textMuted),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                if (gpaFormat.isNotEmpty)
                  Text('G/P/A/C: $gpaFormat',
                      style: const TextStyle(fontSize: 13)),
                if (_value(consulta.peso) != null)
                  Text('Peso: ${consulta.peso} kg',
                      style: const TextStyle(fontSize: 13)),
                if (_value(consulta.diagnostico) != null)
                  Text('Dx: ${consulta.diagnostico}',
                      maxLines: _expanded ? null : 1,
                      overflow: _expanded ? null : TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: AppTheme.textSecondary)),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onEdit != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    color: AppTheme.primary,
                    tooltip: 'Editar consulta',
                    onPressed: widget.onEdit,
                  ),
                if (widget.onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    color: AppTheme.error,
                    tooltip: 'Eliminar consulta',
                    onPressed: widget.onDelete,
                  ),
              ],
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (gpaFormat.isNotEmpty) _detailRow('G/P/A/C', gpaFormat),
                  if (consulta.fpp != null)
                    _detailRow('FPP', _fmtDate(consulta.fpp!)),
                  _detailRow('UR', consulta.ur),
                  if (_value(consulta.peso) != null)
                    _detailRow('Peso', '${consulta.peso} kg'),
                  _detailRow('Presión arterial', consulta.presionArterial),
                  if (_value(consulta.alturaUterina) != null)
                    _detailRow('Altura uterina',
                        '${consulta.alturaUterina} cm'),
                  _detailRow('Frecuencia fetal', consulta.frecuenciaFetal),
                  _detailRow('Diagnóstico', consulta.diagnostico),
                  _detailRow('Tratamiento', consulta.tratamiento),
                  _detailRow('Plan', consulta.plan),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
