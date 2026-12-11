import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/theme.dart';
import '../config/theme_preference.dart';
import '../navigation/route_names.dart';
import '../navigation/admin_navigation.dart';
import '../navigation/clinical_navigation.dart';
import '../navigation/warehouse_navigation.dart';
import '../models/especialidad_tipo.dart';
import '../repositories/organization_repository.dart';

export '../navigation/admin_navigation.dart' show AdminSection;
export '../navigation/clinical_navigation.dart' show ClinicalSection;
export '../navigation/warehouse_navigation.dart' show WarehouseSection;

enum AppModule { organization, clinic, warehouse, settings }

// Presentation state only; does not change routes or organization selection.
final _sidebarCollapsedProvider = StateProvider<bool>((ref) => false);

/// Allows existing page headers to avoid repeating global controls on wide views.
class ApplicationShellScope extends InheritedWidget {
  const ApplicationShellScope({
    super.key,
    required this.showOrganization,
    required super.child,
  });

  final bool showOrganization;

  static ApplicationShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ApplicationShellScope>();

  @override
  bool updateShouldNotify(ApplicationShellScope oldWidget) =>
      showOrganization != oldWidget.showOrganization;
}

/// Adds application chrome while retaining the page's header, scroll views,
/// actions and enclosing Navigator/PopScope. Mobile keeps its existing Scaffold.
class ApplicationScaffold extends StatelessWidget {
  const ApplicationScaffold({
    super.key,
    required this.module,
    this.appBar,
    this.adminSection,
    this.clinicalSection,
    this.clinicalScope,
    this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset,
  });

  final AppModule module;
  final AdminSection? adminSection;
  final ClinicalSection? clinicalSection;
  final ClinicScope? clinicalScope;
  final PreferredSizeWidget? appBar;
  final Widget? body, floatingActionButton, bottomNavigationBar;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    // Isolated presentations can still render without an application provider.
    if (context
            .getElementForInheritedWidgetOfExactType<
              UncontrolledProviderScope
            >() ==
        null) {
      return Scaffold(
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomNavigationBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      );
    }
    return _ApplicationShell(page: this);
  }
}

class _ApplicationShell extends ConsumerStatefulWidget {
  const _ApplicationShell({required this.page});
  final ApplicationScaffold page;

  @override
  ConsumerState<_ApplicationShell> createState() => _ApplicationShellState();
}

class _ApplicationShellState extends ConsumerState<_ApplicationShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final organization =
        ref.watch(organizationContextProvider) ?? OrganizationRepository.current;
    final collapsed = ref.watch(_sidebarCollapsedProvider);
    final esMedico = organization?.medico == true;
    final clinicalSections = ClinicalSection.visibles(medico: esMedico);
    final activeAdminSection =
        page.adminSection ??
        AdminSection.forRoute(ModalRoute.of(context)?.settings.name);
    final activeSection =
        page.clinicalSection ??
        ClinicalSection.forRoute(
          ModalRoute.of(context)?.settings.name,
          medico: esMedico,
        );
    final activeWarehouseSection = WarehouseSection.forRoute(
      ModalRoute.of(context)?.settings.name,
    );
    final scope =
        page.clinicalScope ??
        ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
    void navigate(String route) {
      final current = ModalRoute.of(context)?.settings.name;
      if (current == route) return;
      // Settings se apila encima para permitir regresar con el botón Atrás.
      if (route == RouteNames.settings) {
        Navigator.pushNamed(context, route, arguments: {'scope': scope.key});
      } else {
        Navigator.pushReplacementNamed(
          context,
          route,
          arguments: {'scope': scope.key},
        );
      }
    }

    // El administrador de empresa ve la misma navegación que la vista previa ADMIN.
    // La pantalla de organización solo es accesible a admins (lo garantiza el guard de rutas),
    // así que mostramos la navegación completa aunque el contexto aún no esté seleccionado.
    final companyAdmin =
        organization?.administrador == true ||
        (page.module == AppModule.organization &&
            Supabase.instance.client.auth.currentSession != null);
    final entries = <_ShellDestination>[
      // Administrador de empresa: solo secciones admin (org, consultas, movimientos).
      if (companyAdmin)
        for (final section in AdminSection.values)
          _ShellDestination(
            AppModule.organization,
            section.label,
            section.icon,
            section.route,
            section: section,
          ),
      // Módulo clínico: médicos, asistentes y admins de sucursal (no companyAdmin).
      if (!companyAdmin &&
          (organization?.medico == true || organization?.agenda == true) &&
          organization?.clinicaDisponible == true)
        for (final section in clinicalSections)
          _ShellDestination(
            AppModule.clinic,
            section == clinicalSections.first
                ? 'Módulo Clínico'
                : section.label,
            section.icon,
            section.route,
            section: section,
          ),
      if (!companyAdmin &&
          organization?.agenda == true &&
          organization?.clinicaDisponible == true)
        const _ShellDestination(
          AppModule.clinic,
          'Formularios',
          Icons.assignment_outlined,
          RouteNames.clinicalForms,
        ),
      // Módulo bodega: rol inventario (no companyAdmin).
      if (!companyAdmin && organization?.warehouse == true)
        for (final section in WarehouseSection.values)
          _ShellDestination(
            AppModule.warehouse,
            section.label,
            section.icon,
            section.route,
            section: section,
          ),
      if (!companyAdmin && organization?.warehouse == true)
        const _ShellDestination(
          AppModule.warehouse,
          'Solicitudes',
          Icons.notifications_active_outlined,
          RouteNames.solicitudesBodega,
        ),
      const _ShellDestination(
        AppModule.settings,
        'Configuración',
        Icons.settings_outlined,
        RouteNames.settings,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final desktop = constraints.maxWidth >= 1024;
        final expanded = desktop && !collapsed;
        final showOrganization = desktop && organization?.administrador == true;
        final header = wide
            ? PreferredSize(
                preferredSize: Size(
                  double.infinity,
                  math.max(64, page.appBar?.preferredSize.height ?? 0),
                ),
                child: ApplicationHeader(
                  appBar: page.appBar,
                  organization: showOrganization ? organization : null,
                ),
              )
            : page.appBar;
        // Build a compact top-level navigation bar for non-desktop widths.
        // Shows all primary destinations so every module is reachable without a sidebar.
        final topEntries = [
          for (final entry in entries)
            if (entry.section == null ||
                entry.section == ClinicalSection.values.first ||
                entry.section == WarehouseSection.values.first)
              entry,
        ];
        final topIndex = topEntries.indexWhere(
          (e) => e.module == page.module &&
              (e.section == null || e.section == activeSection),
        ).clamp(0, topEntries.length - 1);

        Widget? compactBottomNav;
        if (!wide) {
          if (companyAdmin) {
            final adminSections = AdminSection.values;
            compactBottomNav = NavigationBar(
              selectedIndex: adminSections
                  .indexOf(activeAdminSection)
                  .clamp(0, adminSections.length - 1),
              onDestinationSelected: (i) => navigate(adminSections[i].route),
              destinations: [
                for (final s in adminSections)
                  NavigationDestination(icon: Icon(s.icon), label: s.label),
              ],
            );
          } else if (page.module == AppModule.clinic) {
            compactBottomNav = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (page.bottomNavigationBar != null) page.bottomNavigationBar!,
                NavigationBar(
                  selectedIndex: clinicalSections
                      .indexOf(activeSection)
                      .clamp(0, clinicalSections.length - 1),
                  onDestinationSelected: (i) =>
                      navigate(clinicalSections[i].route),
                  destinations: [
                    for (final s in clinicalSections)
                      NavigationDestination(
                        icon: Icon(s.icon),
                        label: s.label,
                      ),
                  ],
                ),
              ],
            );
          } else if (page.module == AppModule.warehouse) {
            final warehouseSections = WarehouseSection.values;
            compactBottomNav = NavigationBar(
              selectedIndex: warehouseSections
                  .indexOf(activeWarehouseSection)
                  .clamp(0, warehouseSections.length - 1),
              onDestinationSelected: (i) => navigate(warehouseSections[i].route),
              destinations: [
                for (final s in warehouseSections)
                  NavigationDestination(icon: Icon(s.icon), label: s.label),
              ],
            );
          } else if (topEntries.length > 1) {
            compactBottomNav = NavigationBar(
              selectedIndex: topIndex,
              onDestinationSelected: (i) => navigate(topEntries[i].route),
              destinations: [
                for (final e in topEntries)
                  NavigationDestination(
                    icon: Icon(e.icon),
                    label: e.module == AppModule.clinic
                        ? 'Clínico'
                        : e.label,
                  ),
              ],
            );
          } else {
            compactBottomNav = page.bottomNavigationBar;
          }
        }

        final content = Scaffold(
          key: _scaffoldKey,
          appBar: header,
          resizeToAvoidBottomInset: page.resizeToAvoidBottomInset,
          floatingActionButton: page.floatingActionButton,
          bottomNavigationBar: wide ? page.bottomNavigationBar : compactBottomNav,
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: desktop ? 24 : 0),
            child: page.body,
          ),
        );
        return wide
            ? ApplicationShellScope(
                showOrganization: showOrganization,
                child: Row(
                  children: [
                    _ApplicationSidebar(
                      expanded: expanded,
                      canCollapse: true,
                      destinations: entries,
                      activeModule: page.module,
                      activeAdminSection: activeAdminSection,
                      activeSection: activeSection,
                      activeWarehouseSection: activeWarehouseSection,
                      onNavigate: navigate,
                      onCollapse: () =>
                          ref.read(_sidebarCollapsedProvider.notifier).state =
                              !collapsed,
                    ),
                    Expanded(child: content),
                  ],
                ),
              )
            : content;
      },
    );
  }
}

class _ShellDestination {
  const _ShellDestination(
    this.module,
    this.label,
    this.icon,
    this.route, {
    this.section,
  });
  final Enum? section; // ClinicalSection or WarehouseSection
  final AppModule module;
  final String label, route;
  final IconData icon;
}

class _ApplicationSidebar extends StatelessWidget {
  const _ApplicationSidebar({
    required this.expanded,
    required this.canCollapse,
    required this.destinations,
    required this.activeModule,
    required this.activeAdminSection,
    required this.activeSection,
    required this.activeWarehouseSection,
    required this.onNavigate,
    required this.onCollapse,
  });

  final bool expanded, canCollapse;
  final List<_ShellDestination> destinations;
  final AppModule activeModule;
  final AdminSection activeAdminSection;
  final ClinicalSection activeSection;
  final WarehouseSection activeWarehouseSection;
  final ValueChanged<String> onNavigate;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('application-sidebar'),
      width: expanded ? 220 : 68,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: expanded ? 16 : 0),
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.inventory_2_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'StockMind',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              children: [
                for (final item in destinations) _SidebarItem(
                  item: item,
                  expanded: expanded,
                  isActive: activeModule == item.module &&
                      (item.section == null ||
                       item.section == activeAdminSection ||
                       item.section == activeSection ||
                       item.section == activeWarehouseSection),
                  isSettingsDivider: item.module == AppModule.settings,
                  onTap: () => onNavigate(item.route),
                ),
              ],
            ),
          ),
          if (canCollapse)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: IconButton(
                tooltip: expanded ? 'Contraer' : 'Expandir',
                onPressed: onCollapse,
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                  ),
                ),
                icon: Icon(
                  expanded ? Icons.chevron_left : Icons.chevron_right,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.item,
    required this.expanded,
    required this.isActive,
    required this.isSettingsDivider,
    required this.onTap,
  });

  final _ShellDestination item;
  final bool expanded, isActive, isSettingsDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        bottom: 2,
        top: isSettingsDivider ? 16 : 0,
      ),
      child: Tooltip(
        key: ValueKey('shell-nav-${item.section?.name ?? item.module.name}'),
        message: expanded ? '' : item.label,
        child: Semantics(
          label: expanded ? null : item.label,
          selected: isActive,
          child: Material(
            color: isActive ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSM),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: 11,
                  horizontal: expanded ? 10 : 0,
                ),
                child: Row(
                  mainAxisAlignment: expanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 20,
                      color: isActive ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    if (expanded) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: isActive ? scheme.primary : scheme.onSurface,
                            fontWeight: isActive
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reuses each page's actual AppBar (including back, tabs and actions).
class ApplicationHeader extends StatelessWidget {
  const ApplicationHeader({super.key, this.appBar, this.organization});
  final PreferredSizeWidget? appBar;
  final OrganizationContext? organization;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: appBar ?? const SizedBox()),
          if (organization != null)
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        organization!.empresaNombre ?? 'Mi organización',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        organization!.sucursalNombre ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const ThemeModeMenu(),
          const SizedBox(width: 12),
        ],
      ),
    ),
  );
}
