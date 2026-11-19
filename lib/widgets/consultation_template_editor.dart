import 'package:flutter/material.dart';

import 'especialidad_sections.dart';

/// Edits a detached copy; publishing and authorization belong to the caller.
class ConsultationTemplateEditor extends StatefulWidget {
  const ConsultationTemplateEditor({
    super.key,
    required this.definition,
    required this.onChanged,
  });

  final Map<String, dynamic> definition;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  State<ConsultationTemplateEditor> createState() =>
      _ConsultationTemplateEditorState();
}

class _ConsultationTemplateEditorState
    extends State<ConsultationTemplateEditor> {
  late final fields = (widget.definition['fields'] as List? ?? [])
      .map((field) => Map<String, dynamic>.from(field as Map))
      .toList();
  final previewValues = <String, dynamic>{};
  int revision = 0;

  void _change(VoidCallback change) {
    setState(() {
      change();
      previewValues.clear();
      revision++;
    });
    widget.onChanged({
      ...widget.definition,
      'fields': fields.map((f) => {...f}).toList(),
    });
  }

  Future<void> _edit([int? index]) async {
    final original = index == null ? null : fields[index];
    var label = original?['label'] as String? ?? '';
    var options = (original?['options'] as List? ?? []).join('\n');
    var type = original?['type'] as String? ?? 'text';
    var required = original?['required'] == true;
    final form = GlobalKey<FormState>();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(index == null ? 'Agregar campo' : 'Editar campo'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      initialValue: label,
                      onChanged: (value) => label = value,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del campo',
                      ),
                      maxLength: 120,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Escriba un nombre'
                          : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: type,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de campo',
                      ),
                      items:
                          const {
                                'text': 'Texto',
                                'multiline': 'Texto largo',
                                'number': 'Número',
                                'date': 'Fecha',
                                'select': 'Lista de opciones',
                                'boolean': 'Sí / No',
                              }.entries
                              .map(
                                (entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                              )
                              .toList(),
                      onChanged: (value) => setLocal(() => type = value!),
                    ),
                    if (type == 'select')
                      TextFormField(
                        initialValue: options,
                        onChanged: (value) => options = value,
                        decoration: const InputDecoration(
                          labelText: 'Opciones (una por línea)',
                        ),
                        maxLines: 4,
                        validator: (value) {
                          final entries = (value ?? '')
                              .split('\n')
                              .map((v) => v.trim())
                              .where((v) => v.isNotEmpty)
                              .toList();
                          return entries.isEmpty ||
                                  entries.toSet().length != entries.length
                              ? 'Incluya opciones sin repetir'
                              : null;
                        },
                      ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Obligatorio'),
                      value: required,
                      onChanged: (value) => setLocal(() => required = value!),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                var next = 1;
                while (fields.any((field) => field['key'] == 'campo_$next')) {
                  next++;
                }
                Navigator.pop(
                  dialogContext,
                  <String, dynamic>{
                    ...?original,
                    'key': original?['key'] ?? 'campo_$next',
                    'label': label.trim(),
                    'type': type,
                    'required': required,
                    if (type == 'select')
                      'options': options
                          .split('\n')
                          .map((v) => v.trim())
                          .where((v) => v.isNotEmpty)
                          .toList(),
                  }..removeWhere(
                    (key, value) => key == 'options' && type != 'select',
                  ),
                );
              },
              child: const Text('Guardar campo'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    _change(() {
      if (index == null) {
        fields.add(result);
      } else {
        fields[index] = result;
      }
    });
  }

  void _move(int from, int to) => _change(() {
    fields.insert(to, fields.removeAt(from));
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < fields.length; i++)
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text(
                  '${fields[i]['label']}${fields[i]['required'] == true ? ' *' : ''}',
                ),
                onTap: () => _edit(i),
                trailing: IconButton(
                  tooltip: 'Quitar campo',
                  onPressed: () => _change(() => fields.removeAt(i)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => _edit(i),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar campo'),
                  ),
                  IconButton(
                    tooltip: 'Subir campo',
                    onPressed: i == 0 ? null : () => _move(i, i - 1),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Bajar campo',
                    onPressed: i == fields.length - 1
                        ? null
                        : () => _move(i, i + 1),
                    icon: const Icon(Icons.arrow_downward),
                  ),
                ],
              ),
            ],
          ),
        ),
      OutlinedButton.icon(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Agregar campo'),
      ),
      const SizedBox(height: 16),
      Text(
        'Vista previa · los datos de prueba no se guardan',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      DynamicSpecialtySection(
        key: ValueKey(revision),
        definition: {'fields': fields},
        values: previewValues,
        onChanged: (key, value) => previewValues[key] = value,
      ),
    ],
  );
}
