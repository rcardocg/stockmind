import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/inventory_qr.dart';

/// Labels intentionally exclude quantities/locations: those are looked up live.
Future<Uint8List> buildInventoryQrPdf(InventoryQr qr, String title) async {
  final document = pw.Document();
  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a6,
      build: (_) => pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              'StockMind',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            pw.Text(title, textAlign: pw.TextAlign.center),
            pw.SizedBox(height: 12),
            pw.Container(
              color: PdfColors.white,
              padding: const pw.EdgeInsets.all(16),
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: qr.value,
                width: 150,
                height: 150,
                drawText: false,
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              qr.value,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    ),
  );
  return document.save();
}
