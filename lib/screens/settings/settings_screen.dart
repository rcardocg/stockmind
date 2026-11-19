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
        padding: AppTheme.pagePadding,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = _SettingsCategoryCard(
      title: 'Mi cuenta',
      icon: Icons.person_outline,
      description: 'Tu identidad en StockMind.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (user != null) ...[
            Text(user!.fullName, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppTheme.spaceXS),
            SelectableText(user!.email),
            if (organization != null) ...[
              const SizedBox(height: AppTheme.spaceSM),
              _SettingsNote(organization!.nombreRol),
              if (ApplicationShellScope.maybeOf(context)?.showOrganization !=
                  true)
                _SettingsNote(
                  [organization!.empresaNombre, organization!.sucursalNombre]
                      .whereType<String>()
                      .where((value) => value.isNotEmpty)
                      .join(' · '),
                ),
            ],
          ] else
            Text(
              development == null
                  ? 'Inicia sesión para consultar la información de tu cuenta.'
                  : 'Vista de desarrollo. No representa una cuenta autenticada.',
            ),
          const SizedBox(height: AppTheme.spaceMD),
          if (user != null)
            _AccountActions(userId: user!.id, email: user!.email)
          else if (development == null)
            TextButton.icon(
              onPressed: () => Navigator.pushNamed(context, RouteNames.LOGIN),
              icon: const Icon(Icons.login),
              label: const Text('Iniciar sesión'),
            ),
        ],
      ),
    );
    final appearance = _SettingsCategoryCard(
      title: 'Apariencia',
      icon: Icons.palette_outlined,
      description: 'Personaliza cómo se ve StockMind en este dispositivo.',
      accent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tema', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppTheme.spaceSM),
          const ThemeModeSelector(),
          const SizedBox(height: AppTheme.spaceMD),
          const _SettingsNote(
            'El tema se aplica a toda la aplicación y se guarda automáticamente.',
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Configuración', style: theme.textTheme.headlineMedium),
        const SizedBox(height: AppTheme.spaceSM),
        Text(
          'Tus preferencias personales y las opciones de gestión disponibles para tu perfil.',
          style: AppTheme.styles(context).supportingText,
        ),
        const SizedBox(height: AppTheme.spaceLG),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (constraints.maxWidth < 850 * scale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  account,
                  const SizedBox(height: AppTheme.spaceMD),
                  appearance,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: account),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(flex: 2, child: appearance),
              ],
            );
          },
        ),
        const SizedBox(height: AppTheme.spaceMD),
        if (companyAdmin || warehouse) ...[
          const SizedBox(height: AppTheme.spaceMD),
          _SettingsCategoryCard(
            title: 'Administración',
            icon: Icons.admin_panel_settings_outlined,
            description: 'Opciones según tus permisos actuales.',
            child: AdaptiveClinicalPanels(
              minPanelWidth: 280,
              maxColumns: 3,
              children: [
                if (companyAdmin)
                  _AdministrationGroup(
                    title: 'Organización',
                    description: 'Empresa, sucursales, personal y membresías, especialidades habilitadas.',
                    child: TextButton.icon(
                      icon: const Icon(Icons.business_outlined),
                      label: const Text('Administración de empresa'),
                      onPressed: () => Navigator.pushNamed(
                        context,
                        RouteNames.ADMIN_DASHBOARD,
                      ),
                    ),
                  ),
                if (warehouse)
                  _AdministrationGroup(
                    title: 'Catálogos y almacén',
                    description: 'Productos, ubicaciones y etiquetas QR.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                          label: 'Generar etiquetas QR',
                          icon: Icons.qr_code,
                          route: RouteNames.INVENTORY_QR,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (clinicalForms) ...[
          const SizedBox(height: AppTheme.spaceMD),
          const _SettingsCategoryCard(
            title: 'Formularios de especialidades',
            icon: Icons.edit_document,
            description: 'Administra plantillas y versiones de tu clínica.',
            child: _SettingsLink(
              label: 'Formularios de mis especialidades',
              icon: Icons.tune,
              route: RouteNames.clinicalForms,
            ),
          ),
        ],
        const SizedBox(height: AppTheme.spaceMD),
        _SettingsCategoryCard(
          title: 'Acerca de StockMind',
          icon: Icons.info_outline,
          description: 'Gestión clínica y de inventario.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppConstants.APP_NAME),
              SizedBox(height: AppTheme.spaceSM),
              _SettingsNote(
                'Versión del proyecto: ${AppConstants.APP_VERSION.split(' ').first}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Non-interactive category surface; only existing actions receive callbacks.
class _SettingsCategoryCard extends StatelessWidget {
  const _SettingsCategoryCard({
    required this.title,
    required this.icon,
    required this.description,
    required this.child,
    this.accent = false,
  });

  final String title, description;
  final IconData icon;
  final Widget child;
  final bool accent;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppTheme.bentoDecoration(context, accent: accent),
    child: Card(
      color: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.colors(context).primary),
            const SizedBox(height: AppTheme.spaceMD),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppTheme.spaceSM),
            Text(description, style: AppTheme.styles(context).supportingText),
            const SizedBox(height: AppTheme.spaceLG),
            child,
          ],
        ),
      ),
    ),
  );
}

class _SettingsNote extends StatelessWidget {
  const _SettingsNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTheme.styles(context).supportingText);
}

class _AdministrationGroup extends StatelessWidget {
  const _AdministrationGroup({
    required this.title,
    required this.description,
    required this.child,
  });
  final String title, description;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppTheme.spaceSM),
      Text(description, style: AppTheme.styles(context).supportingText),
      const SizedBox(height: AppTheme.spaceMD),
      child,
    ],
  );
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
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => Navigator.pushNamed(context, route),
    icon: Icon(icon),
    label: Text(label),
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
  Widget build(BuildContext context) => Wrap(
    spacing: AppTheme.spaceSM,
    runSpacing: AppTheme.spaceSM,
    children: [
      TextButton.icon(
        onPressed: busy ? null : recoverPassword,
        icon: const Icon(Icons.lock_reset),
        label: const Text('Recuperar contraseña'),
      ),
      TextButton.icon(
        onPressed: busy ? null : logout,
        icon: const Icon(Icons.logout),
        label: const Text('Cerrar sesión'),
      ),
      if (busy)
        const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
    ],
  );
}
