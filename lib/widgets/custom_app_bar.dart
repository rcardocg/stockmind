/// ═════════════════════════════════════════════
/// FILE: custom_app_bar.dart
/// PURPOSE: Barra de navegación superior con información de usuario, rol y acción de logout
/// STATUS: READY
/// NEXT PHASE: Conectar con sesión activa real y notificaciones en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/theme.dart';
import '../models/enums.dart';
import '../navigation/route_names.dart';
import '../providers/auth_provider.dart';
import '../repositories/organization_repository.dart';
import '../providers/development_provider.dart';

// ╔════════════════════════╗
// ║ WIDGETS                ║
// ╚════════════════════════╝

/// AppBar personalizada para todas las vistas principales de la aplicación
/// Muestra el título, el badge con el rol activo y permite cerrar sesión.
class CustomAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final String title;
  final UserRole? role;
  final VoidCallback? onLogout;

  const CustomAppBar({
    super.key,
    required this.title,
    this.role,
    this.onLogout,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  void _handleLogout(BuildContext context, WidgetRef ref) {
    if (onLogout != null) {
      onLogout!();
      return;
    }

    // Comportamiento de logout por defecto: cierre de sesión real + volver al Login
    ref.read(authProvider.notifier).logout();
    Navigator.pushNamedAndRemoveUntil(
      context,
      RouteNames.LOGIN,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organization = ref.watch(developmentRoleProvider) == null
        ? ref.watch(organizationContextProvider)
        : null;
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          if (role != null)
            Text(
              switch (role!) {
                UserRole.ADMIN => 'Administración',
                UserRole.UNASSIGNED => 'Seleccionar organización',
                UserRole.WAREHOUSE => 'Almacén',
                UserRole.CLINIC => 'Atención clínica',
              },
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
          if (organization?.sucursalNombre != null)
            Text(
              '${organization!.empresaNombre ?? ''} · ${organization.sucursalNombre}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Cerrar Sesión',
          icon: Icon(Icons.logout_rounded, color: AppTheme.error),
          onPressed: () => _handleLogout(context, ref),
        ),
      ],
    );
  }
}
