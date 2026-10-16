/// ═════════════════════════════════════════════
/// FILE: register_movement_screen.dart
/// PURPOSE: Entrada compatible al flujo común de traslados.
/// STATUS: READY
/// NEXT PHASE: Mantener compatibilidad con enlaces existentes.
/// ═════════════════════════════════════════════
library;

import 'package:flutter/material.dart';

import 'inventory_flow_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝
class RegisterMovementScreen extends StatelessWidget {
  const RegisterMovementScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      const InventoryFlowScreen(initialTab: 2);
}
