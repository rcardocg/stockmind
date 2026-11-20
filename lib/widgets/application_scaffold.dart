import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/theme.dart';
import '../config/theme_preference.dart';
import '../models/enums.dart';
import '../navigation/route_names.dart';
import '../navigation/clinical_navigation.dart';
import '../models/especialidad_tipo.dart';
import '../providers/development_provider.dart';
import '../repositories/organization_repository.dart';

export '../navigation/clinical_navigation.dart' show ClinicalSection;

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
    this.clinicalSection,
    this.clinicalScope,
    this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset,
  });

  final AppModule module;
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
    final development = kDebugMode ? ref.watch(developmentRoleProvider) : null;
    final organization = development == null
        ? ref.watch(organizationContextProvider)
        : null;
    final collapsed = ref.watch(_sidebarCollapsedProvider);
    final activeSection =
        page.clinicalSection ??
        ClinicalSection.forRoute(ModalRoute.of(context)?.settings.name);
    final scope =
        page.clinicalScope ??
        ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
    void navigate(String route) {
      if (ModalRoute.of(context)?.settings.name == route) return;
      Navigator.pushReplacementNamed(
        context,
        route,
        arguments: {'scope': scope.key},
      );
    }

    // El administrador de empresa ve la misma navegación que la vista previa ADMIN.
    final companyAdmin =
        development == UserRole.ADMIN ||
        (development == null && organization?.administrador == true);
    final entries = <_ShellDestination>[
      if (companyAdmin)
        _ShellDestination(
          AppModule.organization,
          'Mi organización',
          Icons.business_outlined,
          development == UserRole.ADMIN
              ? RouteNames.ADMIN_DASHBOARD
              : RouteNames.LOGIN,
        ),
      if (companyAdmin ||
          development == UserRole.CLINIC ||
          ((organization?.medico == true || organization?.agenda == true) &&
              organization?.clinicaDisponible == true))
        for (final section in ClinicalSection.values)
          _ShellDestination(
            AppModule.clinic,
            section == ClinicalSection.values.first
                ? 'Módulo Clínico'
                : section.label,
            section.icon,
            section.route,
            section: section,
          ),
      if (organization?.agenda == true && organization?.clinicaDisponible == true)
        const _ShellDestination(
          AppModule.clinic,
          'Formularios',
          Icons.assignment_outlined,
          RouteNames.clinicalForms,
        ),
      if (companyAdmin ||
          development == UserRole.WAREHOUSE ||
          organization?.warehouse == true)
        const _ShellDestination(
          AppModule.warehouse,
          'Almacén',
          Icons.inventory_2_outlined,
          RouteNames.WAREHOUSE_HOME,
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
        final content = Scaffold(
          key: _scaffoldKey,
          appBar: header,
          resizeToAvoidBottomInset: page.resizeToAvoidBottomInset,
          floatingActionButton: page.floatingActionButton,
          bottomNavigationBar: !wide && page.module == AppModule.clinic
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (page.bottomNavigationBar != null)
                      page.bottomNavigationBar!,
                    NavigationBar(
                      selectedIndex: activeSection.index,
                      onDestinationSelected: (index) =>
                          navigate(ClinicalSection.values[index].route),
                      destinations: [
                        for (final section in ClinicalSection.values)
                          NavigationDestination(
                            icon: Icon(section.icon),
                            label: section.label,
                          ),
                      ],
                    ),
                  ],
                )
              : !wide &&
                    page.module == AppModule.organization &&
                    entries.any(
                      (entry) => entry.module == AppModule.organization,
                    )
              ? NavigationBar(
                  selectedIndex: 0,
                  onDestinationSelected: (index) => navigate(
                    [
                      for (final entry in entries)
                        if (entry.section == null ||
                            entry.section == ClinicalSection.values.first)
                          entry,
                    ][index].route,
                  ),
                  destinations: [
                    for (final entry in entries)
                      if (entry.section == null ||
                          entry.section == ClinicalSection.values.first)
                        NavigationDestination(
                          icon: Icon(entry.icon),
                          label: entry.module == AppModule.clinic
                              ? 'Módulo Clínico'
                              : entry.label,
                        ),
                  ],
                )
              : page.bottomNavigationBar,
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: desktop ? 24 : 0),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: page.body,
              ),
            ),
          ),
        );
        return wide
            ? ApplicationShellScope(
                showOrganization: showOrganization,
                child: Row(
                  children: [
                    _ApplicationSidebar(
                      expanded: expanded,
                      canCollapse: desktop,
                      destinations: entries,
                      activeModule: page.module,
                      activeSection: activeSection,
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
  final ClinicalSection? section;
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
    required this.activeSection,
    required this.onNavigate,
    required this.onCollapse,
  });

  final bool expanded, canCollapse;
  final List<_ShellDestination> destinations;
  final AppModule activeModule;
  final ClinicalSection activeSection;
  final ValueChanged<String> onNavigate;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('application-sidebar'),
      width: expanded ? 240 : 72,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    Icons.inventory_2_rounded,
                    color: scheme.primary,
                    size: 28,
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'StockMind',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              children: [
                for (final item in destinations)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: 8,
                      top: item.module == AppModule.settings ? 24 : 0,
                    ),
                    child: Tooltip(
                      key: ValueKey(
                        'shell-nav-${item.section?.name ?? item.module.name}',
                      ),
                      message: expanded ? '' : item.label,
                      child: Semantics(
                        label: expanded ? null : item.label,
                        selected:
                            (activeModule == item.module &&
                            (item.section == null ||
                                item.section == activeSection)),
                        child: Material(
                          color:
                              (activeModule == item.module &&
                                  (item.section == null ||
                                      item.section == activeSection))
                              ? scheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusSM,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => onNavigate(item.route),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (expanded) const SizedBox(width: 12),
                                  Icon(
                                    item.icon,
                                    color:
                                        (activeModule == item.module &&
                                            (item.section == null ||
                                                item.section == activeSection))
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurfaceVariant,
                                  ),
                                  if (expanded) ...[
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        style: TextStyle(
                                          color:
                                              (activeModule == item.module &&
                                                  (item.section == null ||
                                                      item.section ==
                                                          activeSection))
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurface,
                                          fontWeight:
                                              (activeModule == item.module &&
                                                  (item.section == null ||
                                                      item.section ==
                                                          activeSection))
                                              ? FontWeight.w600
                                              : FontWeight.normal,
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
                  ),
              ],
            ),
          ),
          if (canCollapse)
            Padding(
              padding: const EdgeInsets.all(12),
              child: IconButton(
                tooltip: expanded
                    ? 'Contraer navegación'
                    : 'Expandir navegación',
                onPressed: onCollapse,
                icon: Icon(expanded ? Icons.first_page : Icons.last_page),
              ),
            ),
        ],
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
