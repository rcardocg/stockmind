import 'package:flutter/material.dart';

/// Shared fields for organization registration and administration.
Future<Map<String, String>?> showOrganizationForm(
  BuildContext context, {
  required String title,
  required List<String> fields,
  Map<String, Map<String, String>> choices = const {},
  Map<String, String> initial = const {},
  bool selectFirst = false,
  String confirmLabel = 'Guardar',
}) {
  final key = GlobalKey<FormState>();
  final values = <String, String>{
    for (final entry in choices.entries)
      if (entry.value.containsKey(initial[entry.key]))
        entry.key: initial[entry.key]!
      else if (selectFirst && entry.value.isNotEmpty)
        entry.key: entry.value.keys.first,
  };
  return showDialog<Map<String, String>>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        child: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final field in fields)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: choices.containsKey(field)
                        ? DropdownButtonFormField<String>(
                            initialValue: values[field],
                            isExpanded: true,
                            decoration: InputDecoration(labelText: field),
                            items: choices[field]!.entries
                                .map(
                                  (entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(
                                      entry.value,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) values[field] = value;
                            },
                            validator: (value) =>
                                value == null ? 'Requerido' : null,
                          )
                        : TextFormField(
                            initialValue: initial[field] ?? '',
                            onSaved: (value) => values[field] = value!.trim(),
                            obscureText: field.contains('Contraseña'),
                            keyboardType: field == 'Correo'
                                ? TextInputType.emailAddress
                                : TextInputType.text,
                            decoration: InputDecoration(labelText: field),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Requerido';
                              }
                              if (field.contains('Contraseña') &&
                                  value.length < 8) {
                                return 'Use al menos 8 caracteres';
                              }
                              return null;
                            },
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!key.currentState!.validate()) return;
            key.currentState!.save();
            Navigator.pop(context, values);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
