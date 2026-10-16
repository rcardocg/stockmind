/// ═════════════════════════════════════════════
/// FILE: lots_screen.dart
/// PURPOSE: Entrada compatible al flujo común de recepción y revisión de lotes.
/// STATUS: READY
/// NEXT PHASE: Mantener compatibilidad con enlaces existentes.
/// ═════════════════════════════════════════════
library;

import 'package:flutter/material.dart';

import 'inventory_flow_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class LotsScreen extends StatelessWidget {
  const LotsScreen({super.key});
  @override
  Widget build(BuildContext context) => const InventoryFlowScreen();
}
