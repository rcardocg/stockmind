import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Previous clinical values remain separate from the new encounter's inputs.
class TransferContextCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const TransferContextCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final origin = data['origen'] as Map? ?? const {};
    return Card(
      child: Padding(
        padding: AppTheme.sectionPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Contexto de la consulta previa · Solo lectura',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '${origin['medico'] ?? ''} · ${origin['clinica'] ?? ''} · ${origin['fecha_consulta'] ?? ''}',
            ),
            for (final field in const {
              'motivo': 'Motivo del traspaso',
              'hallazgos': 'Hallazgos',
              'indicaciones': 'Indicaciones',
              'observaciones': 'Observaciones',
            }.entries)
              if (data[field.key] != null &&
                  data[field.key].toString().isNotEmpty)
                Text('${field.value}: ${data[field.key]}'),
          ],
        ),
      ),
    );
  }
}
