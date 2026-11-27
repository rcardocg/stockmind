import 'package:flutter/material.dart';

import '../models/inventory_qr.dart';

Future<Set<InventoryQrType>?> showQrConfiguration(
  BuildContext context, {
  Set<InventoryQrType> initial = const {
    InventoryQrType.lote,
    InventoryQrType.estanteria,
  },
}) {
  var selected = {...initial};
  var combined = selected.length > 1;
  return showDialog<Set<InventoryQrType>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('¿Cómo utilizarás los códigos QR en tu inventario?'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final type in InventoryQrType.values)
                  ListTile(
                    leading: Icon(
                      !combined && selected.contains(type)
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text(switch (type) {
                      InventoryQrType.producto => 'Productos',
                      InventoryQrType.lote => 'Lotes',
                      InventoryQrType.estanteria => 'Estanterías',
                      InventoryQrType.cama => 'Camas',
                    }),
                    subtitle: Text(switch (type) {
                      InventoryQrType.producto =>
                        'Identificar productos individuales del catálogo.',
                      InventoryQrType.lote => 'Identificar productos por lote.',
                      InventoryQrType.estanteria =>
                        'Identificar ubicaciones y consultar su contenido.',
                      InventoryQrType.cama =>
                        'Identificar camas clínicas.',
                    }),
                    onTap: () => update(() {
                      combined = false;
                      selected = {type};
                    }),
                  ),
                ListTile(
                  leading: Icon(
                    combined
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  title: const Text('Combinado'),
                  subtitle: const Text('Habilitar varios tipos de QR.'),
                  onTap: () => update(() {
                    combined = true;
                    if (selected.length < 2)
                      selected = InventoryQrType.values.toSet();
                  }),
                ),
                if (combined)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final type in InventoryQrType.values)
                        FilterChip(
                          label: Text(type.label),
                          selected: selected.contains(type),
                          onSelected: (value) => update(() {
                            if (value) {
                              selected.add(type);
                            } else {
                              selected.remove(type);
                            }
                          }),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Cambiar esta selección no elimina etiquetas ni historial.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: selected.isEmpty || (combined && selected.length < 2)
                ? null
                : () => Navigator.pop(context, selected),
            child: const Text('Guardar preferencia'),
          ),
        ],
      ),
    ),
  );
}
