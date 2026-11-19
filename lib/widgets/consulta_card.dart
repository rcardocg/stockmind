/// ═════════════════════════════════════════════
/// FILE: consulta_card.dart
/// PURPOSE: Tarjeta visual de atención médica con trazabilidad clínica completa
/// STATUS: READY
/// NEXT PHASE: Exportación de receta e informe clínico en PDF
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../models/consulta_model.dart';
import '../models/especialidad_tipo.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Componente visual para listar consultas clínicas.
/// Muestra signos vitales, anamnesis, diagnóstico, tratamiento,
/// variables ginecológicas en datos_adicionales y el resultado (Alta / Seguimiento / Derivación).
class ConsultaCard extends StatefulWidget {
  final Consulta consulta;
  final String? especialidadNombre;
  final String? derivadoANombre;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAgendarSeguimiento;

  const ConsultaCard({
    super.key,
    required this.consulta,
    this.especialidadNombre,
    this.derivadoANombre,
    this.onEdit,
    this.onDelete,
    this.onAgendarSeguimiento,
  });

  @override
  State<ConsultaCard> createState() => _ConsultaCardState();
}

class _ConsultaCardState extends State<ConsultaCard> {
  bool _expanded = false;

  void _toggleExpand() => setState(() => _expanded = !_expanded);

  String? _value(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Widget _badge({required String label, required Color color, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vitalChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      margin: const EdgeInsets.only(right: 6, bottom: 6),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surfaceSecondary,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.colors(context).borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.colors(context).primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.6,
          color: AppTheme.colors(context).textSecondary,
        ),
      ),
    );
  }

  Widget _detailRow(String label, String? value) {
    final v = _value(value);
    if (v == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.colors(context).textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.colors(context).textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.consulta;
    final isEmergencia = c.tipoConsulta == 'emergencia';

    // Slot por especialidad vía enum (inferido de datos_adicionales para
    // compatibilidad con consultas ya guardadas).
    final tipoDatos = tipoDeDatosAdicionales(c.datosAdicionales);
    final gpaFormat = [
      c.g,
      c.p,
      c.a,
      c.c,
    ].where((v) => v != null && v.isNotEmpty).join('/');
    final snapshotFields = (c.plantillaSnapshot?['fields'] as List? ?? [])
        .whereType<Map>()
        .toList();
    final snapshotKeys = snapshotFields.map((field) => field['key']).toSet();
    final hasGineData =
        c.plantillaSnapshot == null &&
        tipoDatos == EspecialidadTipo.ginecologia;
    // Claves no-gine para reuso futuro (otras especialidades): se listan
    // genéricamente sin asumir ginecología.
    const gineKeys = {
      'g',
      'p',
      'a',
      'c',
      'fpp',
      'ur',
      'altura_uterina',
      'frecuencia_fetal',
    };
    final extrasGenericos = (c.datosAdicionales ?? {}).entries
        .where(
          (e) => c.plantillaSnapshot != null
              ? !snapshotKeys.contains(e.key)
              : !gineKeys.contains(e.key),
        )
        .toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(
          color: isEmergencia
              ? AppTheme.colors(context).error.withOpacity(0.5)
              : AppTheme.colors(context).borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: _toggleExpand,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            leading: CircleAvatar(
              backgroundColor: isEmergencia
                  ? AppTheme.colors(context).errorSoft
                  : AppTheme.colors(context).primarySoft,
              foregroundColor: isEmergencia
                  ? AppTheme.colors(context).error
                  : AppTheme.colors(context).primary,
              child: Icon(
                isEmergencia
                    ? Icons.emergency_rounded
                    : Icons.medical_information_rounded,
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    'Consulta · ${_fmtDate(c.fechaConsulta)}',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                if (isEmergencia)
                  _badge(
                    label: 'Emergencia',
                    color: AppTheme.colors(context).error,
                    icon: Icons.bolt_rounded,
                  )
                else
                  _badge(
                    label: 'Cita',
                    color: AppTheme.colors(context).primary,
                    icon: Icons.calendar_today_rounded,
                  ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: AppTheme.colors(context).textMuted,
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                if (widget.especialidadNombre != null)
                  Text(
                    'Especialidad: ${widget.especialidadNombre}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                if (_value(c.diagnostico) != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Dx: ${c.diagnostico}',
                    maxLines: _expanded ? null : 2,
                    overflow: _expanded ? null : TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.colors(context).textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                // Resultado badge
                Row(
                  children: [
                    if (c.resultado == 'alta')
                      _badge(
                        label: 'Alta Médica',
                        color: AppTheme.colors(context).success,
                        icon: Icons.check_circle_outline,
                      )
                    else if (c.resultado == 'seguimiento' ||
                        c.requiereSeguimiento)
                      _badge(
                        label: c.fechaSeguimiento != null
                            ? 'Seguimiento: ${_fmtDate(c.fechaSeguimiento!)}'
                            : 'Requiere Seguimiento',
                        color: AppTheme.colors(context).warning,
                        icon: Icons.replay_rounded,
                      )
                    else if (c.resultado == 'derivacion')
                      _badge(
                        label: widget.derivadoANombre != null
                            ? 'Derivado a: ${widget.derivadoANombre}'
                            : 'Derivación médica',
                        color: AppTheme.colors(context).secondary,
                        icon: Icons.arrow_outward_rounded,
                      ),
                    if (_value(c.ubicacion) != null) ...[
                      const SizedBox(width: 6),
                      _badge(
                        label: c.ubicacion!,
                        color: AppTheme.colors(context).brandPurple,
                        icon: Icons.meeting_room_outlined,
                      ),
                    ],
                  ],
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onEdit != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.edit_outlined, size: 19),
                    color: AppTheme.colors(context).primary,
                    tooltip: 'Editar consulta',
                    onPressed: widget.onEdit,
                  ),
                if (widget.onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.delete_outline_rounded, size: 19),
                    color: AppTheme.colors(context).error,
                    tooltip: 'Eliminar consulta',
                    onPressed: widget.onDelete,
                  ),
              ],
            ),
          ),
          // Chips rápidos de signos vitales (siempre visibles o en resumen)
          if (c.presionArterial != null ||
              c.frecuenciaCardiaca != null ||
              c.temperatura != null ||
              c.peso != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Wrap(
                children: [
                  if (c.presionArterial != null &&
                      c.presionArterial!.isNotEmpty)
                    _vitalChip(
                      Icons.favorite_border_rounded,
                      'PA: ${c.presionArterial}',
                    ),
                  if (c.frecuenciaCardiaca != null)
                    _vitalChip(
                      Icons.monitor_heart_outlined,
                      'FC: ${c.frecuenciaCardiaca} lpm',
                    ),
                  if (c.temperatura != null)
                    _vitalChip(
                      Icons.thermostat_rounded,
                      'Temp: ${c.temperatura}°C',
                    ),
                  if (c.peso != null)
                    _vitalChip(Icons.scale_rounded, 'Peso: ${c.peso} kg'),
                  if (c.altura != null)
                    _vitalChip(Icons.height_rounded, 'Alt: ${c.altura} cm'),
                ],
              ),
            ),
          if (_expanded) ...[
            Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Anamnesis / Motivo
                  if (_value(c.quejaPrincipal) != null) ...[
                    _sectionTitle('Motivo / Queja Principal'),
                    Text(c.quejaPrincipal!, style: TextStyle(fontSize: 13)),
                  ],
                  if (_value(c.antecedentes) != null ||
                      _value(c.alergias) != null ||
                      _value(c.medicamentosActuales) != null) ...[
                    _sectionTitle('Antecedentes y Alergias'),
                    _detailRow('Antecedentes', c.antecedentes),
                    _detailRow('Alergias', c.alergias),
                    _detailRow('Medicamentos actuales', c.medicamentosActuales),
                  ],
                  // Diagnóstico y Tratamiento
                  _sectionTitle('Plan Médico'),
                  _detailRow('Diagnóstico', c.diagnostico),
                  _detailRow('Tratamiento', c.tratamiento),
                  _detailRow('Observaciones', c.observaciones),

                  // Variables por especialidad (FK): gine solo si trae datos gine,
                  // genéricos para cualquier otra especialidad futura.
                  if (snapshotFields.isNotEmpty) ...[
                    _sectionTitle(
                      'Formulario de especialidad · v${c.plantillaVersion}',
                    ),
                    for (final field in snapshotFields)
                      _detailRow(
                        field['label'] as String? ?? field['key'].toString(),
                        c.datosAdicionales?[field['key']] is bool
                            ? (c.datosAdicionales![field['key']] == true
                                  ? 'Sí'
                                  : 'No')
                            : c.datosAdicionales?[field['key']]?.toString(),
                      ),
                  ],
                  if (hasGineData) ...[
                    _sectionTitle('Variables de Especialidad (Ginecología)'),
                    if (gpaFormat.isNotEmpty) _detailRow('G/P/A/C', gpaFormat),
                    if (c.fpp != null) _detailRow('FPP', _fmtDate(c.fpp!)),
                    _detailRow('UR', c.ur),
                    if (_value(c.alturaUterina) != null)
                      _detailRow('Altura uterina', '${c.alturaUterina} cm'),
                    _detailRow('Frecuencia fetal', c.frecuenciaFetal),
                  ],
                  if (extrasGenericos.isNotEmpty) ...[
                    _sectionTitle('Variables de Especialidad'),
                    for (final e in extrasGenericos)
                      _detailRow(e.key, e.value?.toString()),
                  ],

                  if (c.referenciaDestino != null) ...[
                    _sectionTitle('Referencia original al enviar'),
                    _detailRow(
                      'Clínica',
                      c.referenciaDestino!['sucursal_nombre'] as String?,
                    ),
                    _detailRow(
                      'Especialidad',
                      c.referenciaDestino!['especialidad_nombre'] as String?,
                    ),
                    _detailRow(
                      'Médico receptor',
                      c.referenciaDestino!['medico_email'] as String?,
                    ),
                    _detailRow(
                      'Fecha propuesta',
                      c.referenciaDestino!['fecha_propuesta'] as String?,
                    ),
                    _detailRow(
                      'Hora propuesta',
                      c.referenciaDestino!['hora_propuesta'] as String? ??
                          'Sin proponer',
                    ),
                    _detailRow(
                      'Motivo de referencia',
                      c.referenciaDestino!['motivo'] as String?,
                    ),
                    _detailRow(
                      'Al enviar',
                      'Disponibilidad sin confirmar. El estado actual y la cita del traspaso se consultan en el buzón.',
                    ),
                  ],

                  // Botón si requiere seguimiento y aún no se agendó
                  if ((c.requiereSeguimiento || c.resultado == 'seguimiento') &&
                      widget.onAgendarSeguimiento != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: widget.onAgendarSeguimiento,
                      icon: Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text('Agendar Cita de Seguimiento'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
