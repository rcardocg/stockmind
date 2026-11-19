/// ═════════════════════════════════════════════
/// FILE: inventory_card.dart
/// PURPOSE: Tarjeta de producto de inventario con stock derivado de lotes y alerta de vencimiento
/// STATUS: READY
/// NEXT PHASE: Acciones editar/despachar por producto en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../models/inventory_item_model.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// Umbral de días para considerar un lote próximo a vencer.

/// Componente visual para listar productos del catálogo de inventario.
/// Muestra el stock como número de lotes asociados y una alerta de
/// vencimiento basada en el lote más próximo por caducar.
class InventoryCard extends StatelessWidget {
  final InventoryItem item;
  final int lotCount;
  final num? available;
  final VoidCallback? onQr;
  final bool consultationOnly;

  /// Fecha de vencimiento más próxima entre los lotes del producto.
  final DateTime? nearestExpiry;

  const InventoryCard({
    super.key,
    required this.item,
    required this.lotCount,
    this.nearestExpiry,
    this.available,
    this.onQr,
    this.consultationOnly = false,
  });

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  ({Color background, Color foreground, String label}) _expiryInfo(
    BuildContext context,
  ) {
    final exp = nearestExpiry;
    if (exp == null) {
      return (
        background: AppTheme.colors(context).surfaceSecondary,
        foreground: AppTheme.colors(context).textSecondary,
        label: 'Sin vencimiento',
      );
    }
    final days = exp.difference(DateTime.now()).inDays;
    if (days < 0) {
      return (
        background: AppTheme.colors(context).errorSoft,
        foreground: AppTheme.colors(context).error,
        label: 'VENCIDO ${_fmtDate(exp)}',
      );
    }
    if (days <= item.diasAlerta) {
      return (
        background: AppTheme.colors(context).warningSoft,
        foreground: AppTheme.colors(context).warning,
        label: 'VENCE EN $days DÍAS',
      );
    }
    return (
      background: AppTheme.colors(context).successSoft,
      foreground: AppTheme.colors(context).success,
      label: 'VENCE ${_fmtDate(exp)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final expiry = consultationOnly
        ? (
            background: AppTheme.colors(context).surfaceSecondary,
            foreground: AppTheme.colors(context).textSecondary,
            label: 'Vencimiento: consultar lotes',
          )
        : _expiryInfo(context);
    final subtitle = [
      'SKU: ${item.sku}',
      if (item.categoria != null && item.categoria!.isNotEmpty)
        'Cat: ${item.categoria}',
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(color: AppTheme.colors(context).borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.colors(context).primarySoft,
              foregroundColor: AppTheme.colors(context).primary,
              child: Icon(Icons.inventory_2_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.displayName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppTheme.colors(context).textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _BadgeChip(
                        background: AppTheme.colors(context).primarySoft,
                        foreground: AppTheme.colors(context).primary,
                        label: consultationOnly
                            ? 'Existencias no registradas en esta base'
                            : available == null
                            ? '$lotCount lote(s) · Stock pendiente de verificar'
                            : '$available ${item.unidadBase} disponibles',
                      ),
                      _BadgeChip(
                        background: expiry.background,
                        foreground: expiry.foreground,
                        label: expiry.label,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (onQr != null)
              IconButton(
                onPressed: onQr,
                icon: Icon(Icons.qr_code),
                tooltip: 'Ver QR del producto',
              ),
          ],
        ),
      ),
    );
  }
}

/// Etiqueta compacta de estado dentro de la tarjeta.
class _BadgeChip extends StatelessWidget {
  final Color background;
  final Color foreground;
  final String label;

  const _BadgeChip({
    required this.background,
    required this.foreground,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
