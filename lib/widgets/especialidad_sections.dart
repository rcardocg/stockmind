/// ═════════════════════════════════════════════
/// FILE: especialidad_sections.dart
/// PURPOSE: Slots de campos por especialidad para el esqueleto clínico.
/// STATUS: READY
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../config/theme.dart';

// ╔════════════════════════╗
/// WIDGETS / ESPECIALIDAD
// ╚════════════════════════╝

/// Slot Ginecología/Obstetricia: G/P/A/C, FPP, UR, AU, FCF.
///
/// Componente tonto y reutilizable: el esqueleto ([ConsultaFormScreen])
/// le pasa los controllers y solo lo monta cuando el
/// [EspecialidadTipo] es ginecología. El guardado sigue usando las
/// mismas claves en `datos_adicionales`.
class GineExtraSection extends StatelessWidget {
  final TextEditingController gCtrl;
  final TextEditingController pCtrl;
  final TextEditingController aCtrl;
  final TextEditingController cCtrl;
  final TextEditingController urCtrl;
  final TextEditingController auCtrl;
  final TextEditingController fcfCtrl;
  final DateTime? fpp;
  final VoidCallback onPickFpp;

  const GineExtraSection({
    super.key,
    required this.gCtrl,
    required this.pCtrl,
    required this.aCtrl,
    required this.cCtrl,
    required this.urCtrl,
    required this.auCtrl,
    required this.fcfCtrl,
    required this.fpp,
    required this.onPickFpp,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: gCtrl,
                  decoration: const InputDecoration(
                    labelText: 'G (Gestas)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: pCtrl,
                  decoration: const InputDecoration(
                    labelText: 'P (Partos)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: aCtrl,
                  decoration: const InputDecoration(
                    labelText: 'A (Abortos)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: cCtrl,
                  decoration: const InputDecoration(
                    labelText: 'C (Cesáreas)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onPickFpp,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'FPP (Fecha Parto)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    child: Text(
                      fpp == null
                          ? 'Seleccionar…'
                          : '${fpp!.day}/${fpp!.month}/${fpp!.year}',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: urCtrl,
                  decoration: const InputDecoration(
                    labelText: 'UR',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: auCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alt. Uterina (cm)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: fcfCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Frec. Fetal',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Slot Emergencia: por ahora solo núcleo + nota.
///
/// Reserva el punto de extensión para triaje Manchester / prioridad
/// sin duplicar el esqueleto. Cuando se definan sus campos propios,
/// se agregan aquí y en el enum, con sus claves en `datos_adicionales`.
class EmergenciaExtraSection extends StatelessWidget {
  const EmergenciaExtraSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: AppTheme.colors(context).textSecondary,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Emergencia usa el formato general + triaje. Aquí irán sus campos propios (prioridad, Manchester).',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.colors(context).textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empaqueta las claves gine desde texto plano (reutilizado al guardar).
Map<String, dynamic> packGineDatos({
  required String g,
  required String p,
  required String a,
  required String c,
  required DateTime? fpp,
  required String ur,
  required String alturaUterina,
  required String frecuenciaFetal,
}) {
  final datos = <String, dynamic>{};
  String? nn(String v) => v.trim().isEmpty ? null : v.trim();
  final gg = nn(g);
  final pp = nn(p);
  final aa = nn(a);
  final cc = nn(c);
  final uu = nn(ur);
  final au = nn(alturaUterina);
  final ff = nn(frecuenciaFetal);
  if (gg != null) datos['g'] = gg;
  if (pp != null) datos['p'] = pp;
  if (aa != null) datos['a'] = aa;
  if (cc != null) datos['c'] = cc;
  if (fpp != null) datos['fpp'] = fpp.toIso8601String();
  if (uu != null) datos['ur'] = uu;
  if (au != null) datos['altura_uterina'] = au;
  if (ff != null) datos['frecuencia_fetal'] = ff;
  return datos;
}

class DynamicSpecialtySection extends StatelessWidget {
  const DynamicSpecialtySection({
    super.key,
    required this.definition,
    required this.values,
    required this.onChanged,
  });

  final Map<String, dynamic> definition;
  final Map<String, dynamic> values;
  final void Function(String key, dynamic value) onChanged;

  @override
  Widget build(BuildContext context) {
    final fields = (definition['fields'] as List? ?? const [])
        .whereType<Map>()
        .map((field) => Map<String, dynamic>.from(field))
        .toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        children: [
          for (final field in fields) ...[
            _field(field),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _field(Map<String, dynamic> field) {
    final key = field['key'] as String;
    final label = field['label'] as String? ?? key;
    final type = field['type'] as String? ?? 'text';
    final required = field['required'] == true;
    if (type == 'select') {
      final options = (field['options'] as List? ?? const [])
          .map((option) => option.toString())
          .toList();
      return DropdownButtonFormField<String>(
        initialValue: values[key]?.toString(),
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          border: const OutlineInputBorder(),
        ),
        items: options
            .map(
              (option) => DropdownMenuItem(value: option, child: Text(option)),
            )
            .toList(),
        onChanged: (value) => onChanged(key, value),
        validator: required
            ? (value) => value == null || value.isEmpty ? 'Requerido' : null
            : null,
      );
    }
    if (type == 'boolean') {
      return DropdownButtonFormField<bool>(
        initialValue: values[key] as bool?,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          border: const OutlineInputBorder(),
        ),
        items: const [
          DropdownMenuItem(value: true, child: Text('Sí')),
          DropdownMenuItem(value: false, child: Text('No')),
        ],
        onChanged: (value) => onChanged(key, value),
        validator: required
            ? (value) => value == null ? 'Requerido' : null
            : null,
      );
    }
    return TextFormField(
      initialValue: values[key]?.toString() ?? '',
      keyboardType: type == 'number'
          ? const TextInputType.numberWithOptions(decimal: true)
          : type == 'date'
          ? TextInputType.datetime
          : TextInputType.text,
      maxLines: type == 'multiline' ? 3 : 1,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        hintText: type == 'date' ? 'AAAA-MM-DD' : null,
        border: const OutlineInputBorder(),
      ),
      onChanged: (value) => onChanged(key, value.trim()),
      validator: (value) {
        if (required && (value == null || value.trim().isEmpty))
          return 'Requerido';
        if (value != null &&
            value.isNotEmpty &&
            type == 'number' &&
            num.tryParse(value) == null)
          return 'Número inválido';
        if (value != null &&
            value.isNotEmpty &&
            type == 'date' &&
            DateTime.tryParse(value) == null)
          return 'Fecha inválida';
        return null;
      },
    );
  }
}
