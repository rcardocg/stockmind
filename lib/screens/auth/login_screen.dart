/// ═════════════════════════════════════════════
/// FILE: login_screen.dart
/// PURPOSE: Pantalla de inicio de sesión con Supabase Auth y redirección por rol
/// STATUS: READY
/// NEXT PHASE: Recuperación de contraseña y 2FA en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../navigation/app_router.dart';
import '../../navigation/route_names.dart';
import '../../providers/auth_provider.dart';
import '../../utils/app_logger.dart';

// ╔════════════════════════╗
// ║ SCREENS / AUTH         ║
// ╚════════════════════════╝

class LoginScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: LoginScreen
  /// PURPOSE: Inicio de sesión y enrutamiento por rol
  /// ROLE: PÚBLICO (Pre-login)
  /// ─────────────────────────────────────
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  bool isLoading = false;
  String errorMessage = '';

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  Future<void> _restoreSession() async {
    final notifier = ref.read(authProvider.notifier);
    await notifier.loadCurrentUser();
    final user = ref.read(authProvider);
    if (!mounted || user == null) return;

    AppLogger.log('LOGIN: sesión restaurada para ${user.email}');
    Navigator.pushReplacementNamed(
      context,
      AppRouter.getHomeRouteForRole(user.role),
    );
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final success = await ref
          .read(authProvider.notifier)
          .login(_emailController.text.trim(), _passwordController.text);

      if (!mounted) return;

      if (success) {
        final role = ref.read(currentRoleProvider);
        if (role == null) {
          setState(() => errorMessage = 'No se pudo determinar el rol del usuario.');
        } else {
          Navigator.pushReplacementNamed(
            context,
            AppRouter.getHomeRouteForRole(role),
          );
        }
      } else {
        setState(() => errorMessage =
            'Credenciales inválidas o cuenta inactiva. Verifica tus datos.');
      }
    } catch (e) {
      setState(() => errorMessage = 'Error al iniciar sesión: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ DEV LOGIN · NO TOCAR                  ║
  // ╚═══════════════════════════════════════╝
  // Entra sin Supabase Auth usando el rol seleccionado.
  // NO TOCAR: se elimina cuando existan usuarios reales.
  Future<void> _enterAsDev(UserRole role) async {
    FocusScope.of(context).unfocus();
    AppLogger.warning('LOGIN: acceso rápido de desarrollo como ${role.name}');
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      await ref.read(authProvider.notifier).loginAsDev(role);
      if (!mounted) return;

      AppLogger.log('LOGIN: navegando al home de ${role.name} (DEV)');
      Navigator.pushReplacementNamed(
        context,
        AppRouter.getHomeRouteForRole(role),
      );
    } catch (e) {
      setState(() => errorMessage = 'Error al entrar: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // ─────────────────────────────────────
  // TEMPORAL (con permiso): accesos por módulo de especialidad.
  // La FK se resuelve POST-login en ClinicHome (pre-login no hay sesión
  // para leer `especialidades` por RLS). Revertir junto a DEV LOGIN.
  // ─────────────────────────────────────
  Future<void> _enterModuloEspecialidad(String scopeKey) async {
    FocusScope.of(context).unfocus();
    AppLogger.warning('LOGIN: acceso temporal a módulo $scopeKey (DEV)');
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      await ref.read(authProvider.notifier).loginAsDev(UserRole.CLINIC);
      if (!mounted) return;

      Navigator.pushReplacementNamed(
        context,
        RouteNames.CLINIC_HOME,
        arguments: {'scope': scopeKey},
      );
    } catch (e) {
      setState(() => errorMessage = 'Error al entrar: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _handleForgotPassword() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recuperar Contraseña'),
        content: const Text(
          'Se ha enviado una solicitud de restablecimiento.\n(Pendiente en Fase 3 con resetPassword de Supabase Auth)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.authBackgroundGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  gradient: AppTheme.primaryGradient,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.inventory_2_rounded,
                                  size: 34,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'StockMind',
                                style: TextStyle(
                                    fontSize: 26, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Gestión Modular de Almacén y Clínica',
                                style: TextStyle(
                                    color: AppTheme.textSecondary, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        if (errorMessage.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.errorSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              errorMessage,
                              style: const TextStyle(
                                  color: AppTheme.error, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                      // Campos de inicio de sesión
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Correo Electrónico',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() => _obscurePassword = !_obscurePassword);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _handleForgotPassword,
                          child: const Text('¿Olvidaste tu contraseña?'),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Botón Login
                      ElevatedButton(
                        onPressed: isLoading ? null : _handleLogin,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Iniciar Sesión', style: TextStyle(fontSize: 16)),
                      ),
                      const SizedBox(height: 12),

                      // Registro
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('¿No tienes cuenta?', style: TextStyle(fontSize: 13)),
                          TextButton(
                            onPressed: () => Navigator.pushNamed(context, RouteNames.SIGNUP),
                            child: const Text('Regístrate', style: TextStyle(fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // ╔═══════════════════════════════════════╗
                      // ║ DEV LOGIN · NO TOCAR                  ║
                      // ║ Acceso rápido por rol (sin Supabase)  ║
                      // ╚═══════════════════════════════════════╝
                      // NO TOCAR: enlaces de desarrollo para entrar sin
                      // usuario creado en Supabase Auth. Quitar sólo cuando
                      // existan usuarios reales para iniciar sesión.
                      const Divider(color: AppTheme.borderSubtle),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.emergency_rounded,
                              size: 14, color: AppTheme.warning),
                          const SizedBox(width: 6),
                          const Text(
                            'DEV LOGIN · NO TOCAR',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: AppTheme.warning,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Acceso rápido sin iniciar sesión (sin credenciales).',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: isLoading ? null : () => _enterAsDev(UserRole.CLINIC),
                        icon: const Icon(Icons.local_hospital_outlined, size: 18),
                        label: const Text('Entrar como CLINIC'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: const BorderSide(color: AppTheme.primary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: isLoading ? null : () => _enterAsDev(UserRole.WAREHOUSE),
                        icon: const Icon(Icons.warehouse_outlined, size: 18),
                        label: const Text('Entrar como WAREHOUSE'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: const BorderSide(color: AppTheme.primary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: isLoading ? null : () => _enterAsDev(UserRole.ADMIN),
                        icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                        label: const Text('Entrar como ADMIN'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.brandPurple,
                          side: const BorderSide(color: AppTheme.brandPurple),
                        ),
                      ),
                      // ─────────────────────────────────
                      // TEMPORAL (con permiso) · Módulos por especialidad
                      // Revertir junto a DEV LOGIN.
                      // ─────────────────────────────────
                      const SizedBox(height: 12),
                      const Divider(color: AppTheme.borderSubtle),
                      const SizedBox(height: 4),
                      const Text(
                        'TEMPORAL · MÓDULOS POR ESPECIALIDAD',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: AppTheme.warning,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Cada módulo filtra pacientes, citas y consultas por su especialidad (FK).',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed:
                            isLoading ? null : () => _enterModuloEspecialidad('gine'),
                        icon: const Icon(Icons.pregnant_woman_rounded, size: 18),
                        label: const Text('Módulo Clínico Ginecología'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: const BorderSide(color: AppTheme.primary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed:
                            isLoading ? null : () => _enterModuloEspecialidad('emer'),
                        icon: const Icon(Icons.emergency_rounded, size: 18),
                        label: const Text('Módulo Clínico Emergencia'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.error,
                          side: const BorderSide(color: AppTheme.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }
}
