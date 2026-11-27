/// ═════════════════════════════════════════════
/// FILE: inventory_qr.dart
/// PURPOSE: Contrato versionado para etiquetas QR de lotes y estanterías
/// STATUS: READY
/// NEXT PHASE: Reutilizar los identificadores al registrar traslados
/// ═════════════════════════════════════════════
library;

// ╔════════════════════════╗
// ║ MODELS                 ║
// ╚════════════════════════╝

enum InventoryQrType {
  producto('producto', 'Producto'),
  lote('lote', 'Lote'),
  estanteria('estanteria', 'Estantería'),
  cama('cama', 'Cama');

  const InventoryQrType(this.key, this.label);
  final String key;
  final String label;
}

/// La etiqueta guarda identidad, nunca ubicación, usuarios o autorización.
class InventoryQr {
  final InventoryQrType type;
  final String id;

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  factory InventoryQr({required InventoryQrType type, required String id}) {
    if (!_uuid.hasMatch(id)) {
      throw const FormatException(
        'El identificador de la etiqueta no es válido.',
      );
    }
    return InventoryQr._(type, id.toLowerCase());
  }

  const InventoryQr._(this.type, this.id);

  factory InventoryQr.parse(String value) {
    final parts = value.trim().split(':');
    if (parts.length != 4 || parts[0] != 'stockmind' || parts[1] != 'v1') {
      throw const FormatException(
        'Usa una etiqueta QR de StockMind versión 1.',
      );
    }
    final type = InventoryQrType.values
        .where((type) => type.key == parts[2])
        .firstOrNull;
    if (type == null) {
      throw const FormatException(
        'La etiqueta debe identificar un producto, lote o estantería.',
      );
    }
    return InventoryQr(type: type, id: parts[3]);
  }

  String get value => 'stockmind:v1:${type.key}:$id';
}
