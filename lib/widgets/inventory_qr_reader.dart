import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/inventory_qr.dart';
import '../providers/inventory_flow_provider.dart';
import '../repositories/organization_repository.dart';
import '../screens/warehouse/qr_scanner_screen.dart';

/// Scan only selects an authorized persisted record; it never executes a command.
Future<({InventoryQr qr, Map<String, dynamic> data})?> readInventoryQr(
  BuildContext context,
  WidgetRef ref, {
  InventoryQrType? expectedType,
}) async {
  final original = OrganizationRepository.current;
  final types = await ref.read(inventoryQrTypesProvider.future);
  if (!context.mounted) return null;
  if (expectedType != null && !types.contains(expectedType)) {
    throw const FormatException(
      'Este tipo QR no está habilitado en la organización.',
    );
  }
  final qr = await Navigator.push<InventoryQr>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          QrScannerScreen(expectedType: expectedType, allowedTypes: types),
    ),
  );
  if (qr == null || !context.mounted) return null;
  if (OrganizationRepository.current != original)
    throw const FormatException(
      'La organización cambió. Vuelve a iniciar la lectura.',
    );
  final data = await ref.read(inventoryFlowRepositoryProvider).resolveQr(qr);
  if (!(data['qr_tipos'] as List).contains(qr.type.key))
    throw const FormatException('Este tipo QR dejó de estar habilitado.');
  if (OrganizationRepository.current != original)
    throw const FormatException(
      'La organización cambió. Vuelve a iniciar la lectura.',
    );
  return (qr: qr, data: data);
}

Map<String, dynamic> inventoryQrFields(
  InventoryQr qr,
  Map<String, dynamic> record,
) => switch (qr.type) {
  InventoryQrType.producto => {'producto_id': qr.id},
  InventoryQrType.lote => {
    'producto_id': record['id_producto'],
    'lote_id': qr.id,
    'numero_lote': record['numero_lote'],
    'vencimiento': record['fecha_vencimiento'],
  },
  InventoryQrType.estanteria => {'ubicacion_id': qr.id},
  InventoryQrType.cama => {'cama_id': qr.id},
};
