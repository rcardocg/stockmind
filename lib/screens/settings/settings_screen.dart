/// Global MVP settings over existing session, organization and feature routes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../config/theme_preference.dart';
import '../../config/constants.dart';
import '../../models/enums.dart';
import '../../models/user_model.dart';
import '../../navigation/route_names.dart';
import '../../providers/auth_provider.dart';
import '../../providers/development_provider.dart';
import '../../providers/user_presentation_provider.dart';
import '../../utils/password_recovery.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ApplicationScaffold(
    module: AppModule.settings,
    appBar: AppBar(title: const Text('Configuración')),
    body: ClinicalContent(
      child: SingleChildScrollView(
        key: const ValueKey('settings-scroll'),
        child:
            context
                    .getElementForInheritedWidgetOfExactType<
                      UncontrolledProviderScope
                    >() ==
                null
            ? const _SettingsContent()
            : const _ConnectedSettingsContent(),
      ),
    ),
  );
}

class _ConnectedSettingsContent extends ConsumerWidget {
  const _ConnectedSettingsContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userPresentationProvider);
    return _SettingsContent(
      user: profile.user,
      organization: profile.organization,
      development: profile.development,
      companyAdmin: profile.manageCompany,
      warehouse: profile.manageWarehouse,
      clinicalForms: profile.manageForms,
    );
  }
}

class _SettingsContent extends StatelessWidget {
  const _SettingsContent({
    this.user,
    this.organization,
    this.development,
    this.companyAdmin = false,
    this.warehouse = false,
    this.clinicalForms = false,
  });

  final User? user;
  final OrganizationContext? organization;
  final UserRole? development;
  final bool companyAdmin, warehouse, clinicalForms;

  static String _initials(String fullName, String email) {
    final parts = fullName.trim().split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return email.isNotEmpty ? email[0].toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colors(context);

    Widget sectionHeader(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colors.primary,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Profile header
        if (user != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: colors.primary,
                  child: Text(
                    _initials(user!.fullName, user!.email),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user!.fullName, style: theme.textTheme.titleMedium),
                      SelectableText(
                        user!.email,
                        style: AppTheme.styles(context).supportingText,
                      ),
                      if (organization != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          organization!.nombreRol,
                          style: AppTheme.styles(context).supportingText,
                        ),
                        if (ApplicationShellScope.maybeOf(context)
                                ?.showOrganization !=
                            true)
                          Text(
                            [
                              organization!.empresaNombre,
                              organization!.sucursalNombre,
                            ]
                                .whereType<String>()
                                .where((v) => v.isNotEmpty)
                                .join(' · '),
                            style: AppTheme.styles(context).supportingText,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              development == null
                  ? 'Inicia sesión para consultar la información de tu cuenta.'
                  : 'Vista de desarrollo. No representa una cuenta autenticada.',
            ),
          ),
        const Divider(),
        sectionHeader('Cuenta'),
        if (user != null)
          _AccountActions(userId: user!.id, email: user!.email)
        else if (development == null)
          ListTile(
            leading: const Icon(Icons.login),
            title: const Text('Iniciar sesión'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, RouteNames.LOGIN),
          ),
        const Divider(),
        sectionHeader('Apariencia'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: const ThemeModeSelector(),
        ),
        if (companyAdmin || warehouse) ...[
          const Divider(),
          sectionHeader('Administración'),
          if (companyAdmin)
            ListTile(
              leading: const Icon(Icons.business_outlined),
              title: const Text('Empresa y membresías'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  Navigator.pushNamed(context, RouteNames.ADMIN_DASHBOARD),
            ),
          if (warehouse) ...[
            _SettingsLink(
              label: 'Productos y catálogo',
              icon: Icons.category_outlined,
              route: RouteNames.INVENTORY_LIST,
            ),
            _SettingsLink(
              label: 'Ubicaciones',
              icon: Icons.warehouse_outlined,
              route: RouteNames.SHELVES,
            ),
            _SettingsLink(
              label: 'Etiquetas QR',
              icon: Icons.qr_code,
              route: RouteNames.INVENTORY_QR,
            ),
            _SettingsLink(
              label: 'Sensores IoT',
              icon: Icons.sensors_outlined,
              route: RouteNames.WAREHOUSE_DETALLES,
            ),
          ],
        ],
        if (clinicalForms) ...[
          const Divider(),
          sectionHeader('Formularios'),
          _SettingsLink(
            label: 'Formularios de especialidades',
            icon: Icons.edit_document,
            route: RouteNames.clinicalForms,
          ),
        ],
        const Divider(),
        sectionHeader('Acerca de'),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(AppConstants.APP_NAME),
          subtitle: Text(
            'Versión ${AppConstants.APP_VERSION.split(' ').first}',
          ),
        ),
        const SizedBox(height: AppTheme.spaceLG),
      ],
    );
  }
}

class _SettingsLink extends StatelessWidget {
  const _SettingsLink({
    required this.label,
    required this.icon,
    required this.route,
  });
  final String label, route;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.pushNamed(context, route),
  );
}

class _AccountActions extends ConsumerStatefulWidget {
  const _AccountActions({required this.userId, required this.email});
  final String userId, email;

  @override
  ConsumerState<_AccountActions> createState() => _AccountActionsState();
}

class _AccountActionsState extends ConsumerState<_AccountActions> {
  bool busy = false;

  bool get currentUser =>
      ref.read(authProvider)?.id == widget.userId &&
      ref.read(developmentRoleProvider) == null;

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> recoverPassword() async {
    if (busy || !currentUser) return;
    final actorId = widget.userId;
    final recoveryEmail = widget.email;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recuperar contraseña'),
        content: Text('Enviaremos un enlace de recuperación a $recoveryEmail.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enviar enlace'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        !currentUser ||
        widget.userId != actorId) {
      return;
    }
    setState(() => busy = true);
    try {
      await requestPasswordRecovery(recoveryEmail);
      if (mounted && currentUser && widget.userId == actorId) {
        message('Revisa tu correo para recuperar tu contraseña.');
      }
    } catch (_) {
      if (mounted && currentUser && widget.userId == actorId) {
        message('No se pudo enviar el enlace. Intenta nuevamente.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> logout() async {
    if (busy || !currentUser) return;
    setState(() => busy = true);
    try {
      await ref.read(authProvider.notifier).logout();
      // StockMindApp's existing signedOut listener clears the organization.
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          RouteNames.LOGIN,
          (_) => false,
        );
      }
    } catch (_) {
      message('No se pudo cerrar la sesión. Intenta nuevamente.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const Icon(Icons.lock_reset_outlined),
        title: const Text('Recuperar contraseña'),
        trailing: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.chevron_right),
        enabled: !busy && currentUser,
        onTap: recoverPassword,
      ),
      ListTile(
        leading: const Icon(Icons.logout),
        title: const Text('Cerrar sesión'),
        enabled: !busy && currentUser,
        onTap: logout,
      ),
    ],
  );
}
