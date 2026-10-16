/// ═════════════════════════════════════════════
/// FILE: admin_dashboard_screen.dart
/// PURPOSE: Panel de administración principal para el rol ADMIN
/// STATUS: PLACEHOLDER
/// NEXT PHASE: Conectar métricas globales del sistema y gestión de clínicas en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../navigation/route_names.dart';
import '../../utils/app_logger.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / ADMIN        ║
// ╚════════════════════════╝

class AdminDashboardScreen extends StatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: AdminDashboardScreen
  /// PURPOSE: Panel general de administración y control
  /// ROLE: ADMIN
  /// ─────────────────────────────────────
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  bool isLoading = false;
  String errorMessage = '';

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void initState() {
    super.initState();
    // TODO: Cargar datos en fase 2
    _loadData();
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  Future<void> _loadData() async {
    setState(() => isLoading = true);
    try {
      // TODO: Llamar repository aquí
      AppLogger.log(
        'TODO: _loadData() → Cargar métricas globales de administración',
      );
    } catch (e) {
      setState(() => errorMessage = 'Error: $e');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Panel Administrador',
        role: UserRole.ADMIN,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage.isNotEmpty
          ? Center(child: Text('Error: $errorMessage'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppTheme.contentMaxWidth,
                ),
                child: ListView(
                  padding: AppTheme.pagePadding,
                  children: [
                    const Text('Administración', style: AppTheme.sectionTitle),
                    const SizedBox(height: 8),
                    const Text(
                      'Gestiona el equipo y las sedes, o accede a los módulos de trabajo.',
                      style: AppTheme.supportingText,
                    ),
                    const SizedBox(height: 24),
                    const Card(
                      child: Padding(
                        padding: AppTheme.sectionPadding,
                        child: Text(
                          'Selecciona qué deseas administrar. Las métricas globales aún no están disponibles.',
                          style: AppTheme.supportingText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: const Icon(
                        Icons.manage_accounts_rounded,
                        color: AppTheme.primary,
                      ),
                      title: const Text('Gestión de Usuarios'),
                      subtitle: const Text(
                        'Administrar cuentas y asignación de roles',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        RouteNames.USERS_MANAGEMENT,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.local_hospital_rounded,
                        color: AppTheme.primary,
                      ),
                      title: const Text('Gestión de Clínicas'),
                      subtitle: const Text('Sedes, configuración y sucursales'),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        RouteNames.CLINICS_MANAGEMENT,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.medical_information_rounded,
                        color: AppTheme.primary,
                      ),
                      title: const Text('Gestión de Especialidades'),
                      subtitle: const Text(
                        'Crear y administrar especialidades del hospital',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        RouteNames.ESPECIALIDADES_MANAGEMENT,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.warehouse_rounded,
                        color: AppTheme.primary,
                      ),
                      title: const Text('Abrir almacén'),
                      subtitle: const Text('Supervisar módulo de inventario'),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        RouteNames.WAREHOUSE_HOME,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.medical_services_rounded,
                        color: AppTheme.primary,
                      ),
                      title: const Text('Abrir clínica'),
                      subtitle: const Text('Supervisar módulo clínico'),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap: () =>
                          Navigator.pushNamed(context, RouteNames.CLINIC_HOME),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
