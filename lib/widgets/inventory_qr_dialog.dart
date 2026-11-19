/// ═════════════════════════════════════════════
/// FILE: inventory_qr_dialog.dart
/// PURPOSE: Mostrar y copiar etiquetas QR de registros reales del almacén
/// STATUS: READY
/// NEXT PHASE: Exportar o imprimir etiquetas en lotes
/// ═════════════════════════════════════════════
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:printing/printing.dart';

import '../services/inventory_qr_export.dart';

import '../config/theme.dart';
import '../models/inventory_qr.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

Future<String?> showInventoryQrDialog(
  BuildContext context, {
  required InventoryQr qr,
  required String title,
  required String description,
  Map<String, String> operations = const {},
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: AppTheme.qrDialogWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(description, style: AppTheme.styles(context).supportingText),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: AppTheme.qrImageSize,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: QrImageView(
                      data: qr.value,
                      backgroundColor: AppTheme.qrBackground,
                      eyeStyle: AppTheme.qrEyeStyle,
                      dataModuleStyle: AppTheme.qrModuleStyle,
                      padding: AppTheme.qrPadding,
                      semanticsLabel: 'Etiqueta QR de $title',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                qr.value,
                style: AppTheme.styles(context).supportingText,
              ),
              const SizedBox(height: 8),
              Text(
                'Esta etiqueta identifica el registro. Leerla no mueve inventario.',
                style: AppTheme.styles(context).supportingText,
              ),
            ],
          ),
        ),
      ),
      actions: [
        for (final operation in operations.entries)
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, operation.key),
            child: Text(operation.value),
          ),
        for (final print in [false, true])
          TextButton.icon(
            icon: Icon(print ? Icons.print_outlined : Icons.download_outlined),
            label: Text(print ? 'Imprimir' : 'Descargar PDF'),
            onPressed: () async {
              try {
                final bytes = await buildInventoryQrPdf(qr, title);
                if (print) {
                  await Printing.layoutPdf(
                    onLayout: (_) async => bytes,
                    name: 'StockMind-${qr.type.key}-${qr.id}',
                  );
                } else {
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename: 'stockmind-${qr.type.key}-${qr.id}.pdf',
                  );
                }
              } catch (_) {
                if (dialogContext.mounted)
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo exportar la etiqueta. Vuelve a intentar.',
                      ),
                    ),
                  );
              }
            },
          ),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: qr.value));
            if (!dialogContext.mounted) return;
            ScaffoldMessenger.of(dialogContext)
                .showSnackBar(const SnackBar(content: Text('Código copiado')));
          },
          icon: const Icon(Icons.copy_outlined),
          label: const Text('Copiar código'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}
