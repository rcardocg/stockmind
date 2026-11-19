/// FILE: organization_screen.dart
/// PURPOSE: Selección de membresías, onboarding y administración de organización.
/// STATUS: READY
library;

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../auth/login_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/inventory_qr.dart';
import '../../models/enums.dart';
import '../../providers/development_provider.dart';
import '../../widgets/qr_configuration_dialog.dart';
import '../../repositories/organization_repository.dart';
import '../../navigation/route_names.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_flow_provider.dart';
import 'staff_agenda_screen.dart';
import 'organization_management_section.dart';
import 'organization_overview.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/organization_form_dialog.dart';

class OrganizationScreen extends ConsumerStatefulWidget {
  const OrganizationScreen({super.key});
  @override
  ConsumerState<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends ConsumerState<OrganizationScreen> {
  final repo = OrganizationRepository();
  List<Map<String, dynamic>> companies = [],
      branches = [],
      members = [],
      invitations = [],
      sentInvitations = [],
      ownBranches = [];
  String? company, branch;
  bool busy = true;
  bool membershipsLoaded = false;
  bool baseSchema = false;
  bool clinicEnabled = true;
  bool initialSelectionDone = false;
  String error = '';
  String invitationError = '';
  String notice = '';
  String get uid => repo.client.auth.currentUser!.id;
  bool get developmentPreview =>
      kDebugMode && ref.read(developmentRoleProvider) == UserRole.ADMIN;
  bool get newAccount =>
      membershipsLoaded &&
      !members.any((m) => m['usuario_id'] == uid) &&
      invitations.isEmpty;
  Map<String, dynamic>? get selected =>
      companies.where((x) => x['id'] == company).firstOrNull;
  bool get admin =>
      membershipsLoaded &&
      members.any(
        (m) =>
            m['empresa_id'] == company &&
            m['usuario_id'] == uid &&
            m['rol'] == 'administrador' &&
            m['is_active'] == true,
      );
  @override
  void initState() {
    super.initState();
    if (developmentPreview) {
      busy = false;
    } else {
      reload();
    }
  }

  Future<void> reload({bool refresh = false}) async {
    if (!mounted) return;
    setState(() {
      busy = true;
      error = '';
      invitationError = '';
      if (!refresh) membershipsLoaded = false;
      invitations = [];
      sentInvitations = [];
    });
    try {
      final snapshot = await repo.loadOrganization();
      final basic = snapshot != null;
      List<Map<String, dynamic>> records(String key) =>
          List<Map<String, dynamic>>.from(snapshot![key] as List);
      final c = basic ? records('empresas') : await repo.rows('empresa');
      final m = basic
          ? records('membresias')
          : await repo.rows('usuarios_empresa');
      final b = basic ? records('sucursales') : await repo.rows('sucursales');
      final ub = basic
          ? records('asignaciones')
          : await repo.rows('usuarios_sucursales');
      List<Map<String, dynamic>> i = [];
      String invitationFailure = '';
      try {
        if (!basic) i = await repo.rows('invitaciones_personal');
      } catch (e) {
        invitationFailure =
            'No se pudieron cargar las invitaciones. '
            '${OrganizationRepository.describeError(e)}';
      }
      if (!mounted) return;
      setState(() {
        companies = c
            .where(
              (x) =>
                  x['is_active'] == true &&
                  m.any(
                    (member) =>
                        member['empresa_id'] == x['id'] &&
                        member['usuario_id'] == uid &&
                        member['is_active'] == true,
                  ),
            )
            .toList();
        members = m;
        membershipsLoaded = true;
        baseSchema = basic;
        clinicEnabled = !basic || snapshot['clinica_disponible'] == true;
        invitationError = invitationFailure;
        ownBranches = ub
            .where((x) => x['usuario_id'] == uid && x['is_active'] == true)
            .toList();
        branches = b.where((x) => x['is_active'] == true).toList();
        sentInvitations = i;
        invitations = i
            .where(
              (x) =>
                  x['aceptado_en'] == null &&
                  x['revocado'] == false &&
                  x['email'] ==
                      repo.client.auth.currentUser!.email?.toLowerCase() &&
                  DateTime.parse(x['vence_en']).isAfter(DateTime.now()),
            )
            .toList();
        if (!companies.any((x) => x['id'] == company)) company = null;
        busy = false;
      });
      final ctx = OrganizationRepository.current;
      if (ctx != null &&
          (!companies.any((c) => c['id'] == ctx.empresaId) ||
              !ownBranches.any(
                (u) =>
                    u['empresa_id'] == ctx.empresaId &&
                    u['sucursal_id'] == ctx.sucursalId &&
                    u['rol'] == ctx.rol,
              ) ||
              !branches.any((b) => b['id'] == ctx.sucursalId))) {
        OrganizationRepository.current = null;
        ref.read(organizationContextProvider.notifier).state = null;
        setState(() => branch = null);
      }
      if (!initialSelectionDone && mounted) {
        initialSelectionDone = true;
        if (companies.length == 1) {
          setState(() => company = companies.single['id'] as String);
          final assigned = branches.where(
            (b) =>
                b['empresa_id'] == company &&
                ownBranches.any(
                  (u) =>
                      u['empresa_id'] == company && u['sucursal_id'] == b['id'],
                ),
          );
          if (assigned.length == 1)
            await chooseBranch(assigned.single['id'] as String);
        }
      }
    } catch (e) {
      if (mounted)
        setState(() {
          error =
              'No se pudieron cargar la organización y las membresías. '
              '${OrganizationRepository.describeError(e)}';
          busy = false;
        });
    }
  }

  Future<void> action(Future<void> Function() work) async {
    setState(() {
      busy = true;
      error = '';
      notice = '';
    });
    try {
      await work();
      if (mounted && repo.client.auth.currentSession != null) await reload();
    } catch (e) {
      if (mounted)
        setState(() {
          error = OrganizationRepository.describeError(e);
          busy = false;
        });
    }
  }

  Future<Map<String, String>?> form(
    String title,
    List<String> fields, {
    Map<String, Map<String, String>> choices = const {},
    String confirmLabel = 'Guardar',
  }) async {
    return showOrganizationForm(
      context,
      title: title,
      fields: fields,
      choices: choices,
      confirmLabel: confirmLabel,
    );
  }

  Future<void> createCompany() async {
    final v = await form('Registrar mi empresa', [
      'Nombre',
      'Dirección',
      'Departamento',
      'Municipio',
    ], confirmLabel: 'Registrar empresa');
    if (v == null || !mounted) return;
    Map<String, dynamic>? created;
    await action(() async {
      final result = await repo.client.rpc(
        'crear_empresa_con_qr',
        params: {
          // The existing registration operation requires a QR preference.
          // Keep the dialog's defaults; administrators can configure them later.
          'p_tipos': ['lote', 'estanteria'],
          'p_datos': {
            'nombre': v['Nombre'],
            'tipo': 'hospital',
            'sucursal': 'Sede central',
            'codigo_sucursal': 'SEDE-1',
            'direccion': v['Dirección'],
            'departamento': v['Departamento'],
            'municipio': v['Municipio'],
          },
        },
      );
      created = Map<String, dynamic>.from(result as Map);
      if (mounted)
        setState(() {
          company = created!['empresa']['id'] as String;
          branch = null;
          notice =
              'Hospital y sede central SEDE-1 registrados. '
              'No necesitas volver a crear tu cuenta.';
        });
    });
    if (!mounted || created == null || error.isNotEmpty) return;
    final registrationNotice = notice;
    await chooseBranch(created!['sucursal']['id'] as String);
    if (!mounted || error.isNotEmpty) return;
    setState(() => notice = registrationNotice);
  }

  Future<void> configureQr() async {
    final types = await showQrConfiguration(
      context,
      initial: InventoryQrType.values
          .where(
            (t) => (selected?['qr_tipos'] as List? ?? ['lote', 'estanteria'])
                .contains(t.key),
          )
          .toSet(),
    );
    if (types == null || !mounted) return;
    await action(() async {
      await repo.client.rpc(
        'configurar_qr',
        params: {
          'p_empresa_id': company,
          'p_tipos': types.map((t) => t.key).toList(),
        },
      );
      ref.invalidate(inventoryQrTypesProvider);
    });
  }

  Future<void> chooseBranch(String id) async {
    await action(() async {
      final rows = baseSchema
          ? ownBranches
          : await repo.rows('usuarios_sucursales', empresaId: company);
      final membership = rows
          .where(
            (r) =>
                r['usuario_id'] == uid &&
                r['empresa_id'] == company &&
                r['sucursal_id'] == id &&
                r['is_active'] == true,
          )
          .firstOrNull;
      if (membership == null)
        throw StateError('No tiene una membresía activa en esta sucursal');
      final ctx = OrganizationContext(
        empresaId: company!,
        sucursalId: id,
        tipo: selected!['tipo'],
        rol: membership['rol'],
        administrador: admin,
        consultaOnly: baseSchema,
        clinicaDisponible: clinicEnabled,
        empresaNombre: selected!['nombre'] as String?,
        sucursalNombre:
            branches.firstWhere((b) => b['id'] == id)['nombre'] as String?,
      );
      OrganizationRepository.current = ctx;
      ref.read(organizationContextProvider.notifier).state = ctx;
      ref.invalidate(pendingInventoryCommandProvider);
      await ref.read(authProvider.notifier).loadCurrentUser();
      if (mounted) setState(() => branch = id);
    });
    if (!mounted || error.isNotEmpty) return;
    final ctx = OrganizationRepository.current;
    if (ctx == null || ctx.administrador) return;
    if (ctx.medico && ctx.clinicaDisponible) {
      await Navigator.pushNamed(context, RouteNames.CLINIC_HOME);
    } else if (ctx.agenda && ctx.clinicaDisponible) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const StaffAgendaScreen()),
      );
    } else if (ctx.warehouse) {
      await Navigator.pushNamed(context, RouteNames.WAREHOUSE_HOME);
    }
  }

  Future<void> enableSpecialty() async {
    await action(() async {
      final specialties = await repo.rows('especialidades');
      final v = await form(
        'Habilitar especialidad',
        ['Sucursal', 'Especialidad'],
        choices: {
          'Sucursal': {
            for (final b in branches.where((b) => b['empresa_id'] == company))
              b['id']: b['nombre'],
          },
          'Especialidad': {for (final e in specialties) e['id']: e['nombre']},
        },
      );
      if (v == null) return;
      await repo.operate('habilitar_especialidad', {
        'empresa_id': company,
        'sucursal_id': v['Sucursal'],
        'especialidad_id': v['Especialidad'],
      });
    });
  }

  Future<void> invite() async {
    final v = await form(
      'Invitar personal',
      ['Correo', 'Rol empresa'],
      choices: {
        'Rol empresa': {
          'miembro': 'Miembro',
          'administrador': 'Administrador de empresa',
        },
      },
    );
    if (v == null) return;
    final assignments = <Map<String, dynamic>>[];
    for (final b in branches.where((b) => b['empresa_id'] == company)) {
      if (!mounted) return;
      final a = await form(
        'Asignar ${b['nombre']} (cancelar para omitir)',
        ['Rol'],
        choices: {
          'Rol': {
            for (final r in [
              'administrador_sucursal',
              if (const [
                'hospital',
                'clinica',
                'sanatorio',
                'laboratorio',
              ].contains(selected!['tipo'])) ...[
                'medico',
                'secretaria',
              ],
              'inventario',
              'lector',
            ])
              r: r,
          },
        },
      );
      if (a == null) continue;
      final specs = <String>[];
      if (a['Rol'] == 'medico') {
        final enabled = await repo.client
            .from('sucursal_especialidades')
            .select('especialidad_id,especialidades(nombre)')
            .eq('empresa_id', company!)
            .eq('sucursal_id', b['id'])
            .eq('is_active', true);
        if (!mounted) return;
        final picked = await showDialog<List<String>>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setLocal) => AlertDialog(
              title: const Text('Especialidades del médico'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final s in enabled)
                      CheckboxListTile(
                        title: Text(s['especialidades']['nombre']),
                        value: specs.contains(s['especialidad_id']),
                        onChanged: (v) => setLocal(() {
                          if (v == true) {
                            specs.add(s['especialidad_id']);
                          } else {
                            specs.remove(s['especialidad_id']);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: specs.isEmpty
                      ? null
                      : () => Navigator.pop(context, specs),
                  child: const Text('Asignar'),
                ),
              ],
            ),
          ),
        );
        if (picked == null) continue;
      }
      assignments.add({
        'sucursal_id': b['id'],
        'rol': a['Rol'],
        'especialidades': specs,
      });
    }
    if (assignments.isEmpty) return;
    await action(() async {
      final inv = await repo.operate('invitar', {
        'empresa_id': company,
        'email': v['Correo'],
        'rol_empresa': v['Rol empresa'],
        'asignaciones': assignments,
      });
      try {
        await repo.client.functions.invoke(
          'send-staff-invitation',
          body: {'invitation_id': inv['id']},
        );
      } catch (e) {
        throw StateError(
          'Invitación guardada y disponible al iniciar sesión con ese correo. No se pudo enviar el correo: $e',
        );
      }
    });
  }

  Future<void> assignPatient() async {
    await action(() async {
      if (branch == null) throw StateError('Seleccione una sucursal');
      final patients = await repo.client.rpc(
        'directorio_pacientes',
        params: {'p_empresa_id': company},
      );
      final doctors = await repo.client.rpc(
        'directorio_medicos',
        params: {'p_empresa_id': company, 'p_sucursal_id': branch},
      );
      final v = await form(
        'Compartir atención autorizada',
        ['Paciente', 'Médico', 'Estado'],
        choices: {
          'Paciente': {
            for (final p in patients)
              p['id']: '${p['numero_expediente']} · ${p['nombre']}',
          },
          'Médico': {for (final d in doctors) d['id']: d['email']},
          'Estado': {'true': 'Activo', 'false': 'Revocar'},
        },
      );
      if (v == null) return;
      await repo.operate('asignar_paciente', {
        'empresa_id': company,
        'sucursal_id': branch,
        'paciente_id': v['Paciente'],
        'medico_usuario_id': v['Médico'],
        'is_active': v['Estado'] == 'true',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final contextSelection = ref.watch(organizationContextProvider);
    final ctx = membershipsLoaded ? contextSelection : null;
    if (!developmentPreview &&
        contextSelection != null &&
        !contextSelection.administrador) {
      return ApplicationScaffold(
        module: contextSelection.warehouse
            ? AppModule.warehouse
            : AppModule.clinic,
        appBar: AppBar(title: const Text('Mi cuenta')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Formas parte de una empresa.'),
              const SizedBox(height: 16),
              if (contextSelection.medico && contextSelection.clinicaDisponible)
                FilledButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, RouteNames.CLINIC_HOME),
                  child: const Text('Abrir módulo clínico'),
                ),
              if (contextSelection.warehouse)
                FilledButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, RouteNames.WAREHOUSE_HOME),
                  child: const Text('Abrir almacén'),
                ),
              if (contextSelection.agenda && contextSelection.clinicaDisponible)
                FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const StaffAgendaScreen(),
                    ),
                  ),
                  child: const Text('Abrir agenda'),
                ),
            ],
          ),
        ),
      );
    }
    return ApplicationScaffold(
      module: AppModule.organization,
      appBar: AppBar(
        title: Text(
          admin || developmentPreview
              ? 'Panel Administrador'
              : 'Mi organización',
        ),
        actions: [
          Builder(
            builder: (context) =>
                ApplicationShellScope.maybeOf(context) == null &&
                    !(admin || developmentPreview)
                ? IconButton(
                    tooltip: 'Configuración',
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () =>
                        Navigator.pushNamed(context, RouteNames.settings),
                  )
                : const SizedBox.shrink(),
          ),
          if (kDebugMode)
            IconButton(
              tooltip: 'Ver perfiles de desarrollo',
              icon: const Icon(Icons.switch_account_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const LoginScreen(showDevelopmentAccess: true),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: busy
                ? null
                : () async {
                    if (developmentPreview) {
                      await ref.read(authProvider.notifier).logout();
                      if (!context.mounted) return;
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        RouteNames.LOGIN,
                        (_) => false,
                      );
                    } else {
                      await action(() async {
                        await repo.client.auth.signOut();
                      });
                    }
                  },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: SingleChildScrollView(
            padding: AppTheme.pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (admin || developmentPreview)
                  OrganizationOverview(
                    sites: branches
                        .where((b) => b['empresa_id'] == company)
                        .toList(),
                    members: members
                        .where(
                          (m) =>
                              m['empresa_id'] == company &&
                              m['is_active'] == true,
                        )
                        .toList(),
                    available:
                        !developmentPreview &&
                        membershipsLoaded &&
                        company != null &&
                        error.isEmpty,
                    loading: busy,
                    companyName: selected?['nombre'] as String?,
                    role:
                        ctx?.nombreRol ??
                        (admin ? 'Administrador de empresa' : null),
                  ),
                const SizedBox(height: AppTheme.spaceLG),
                if (developmentPreview) ...[
                  const Text(
                    'Vista de desarrollo: los registros requieren una sesión real.',
                  ),
                  const OrganizationManagementSection(
                    empresaId: '',
                    enabled: false,
                  ),
                ] else
                  Card(
                    child: Padding(
                      padding: AppTheme.sectionPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children:
                            [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.business_rounded,
                                        color: AppTheme.colors(context).primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Empresa y sucursal',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  if (busy) const LinearProgressIndicator(),
                                  if (error.isNotEmpty) Text(error),
                                  if (notice.isNotEmpty) Text(notice),
                                  if (invitationError.isNotEmpty)
                                    Text(invitationError),
                                  if (baseSchema && !clinicEnabled)
                                    const Text(
                                      'Invitaciones y administración clínica avanzada pendientes de habilitar. '
                                      'Puedes registrar tu empresa y consultar sus códigos QR.',
                                    ),
                                  if (!busy &&
                                      (error.isNotEmpty ||
                                          invitationError.isNotEmpty))
                                    TextButton(
                                      onPressed: reload,
                                      child: const Text('Reintentar carga'),
                                    ),
                                  for (final i in invitations)
                                    Card(
                                      child: ListTile(
                                        title: Text(
                                          'Invitación pendiente: ${i['email']}',
                                        ),
                                        subtitle: Text(
                                          'Vence ${i['vence_en']}',
                                        ),
                                        trailing: FilledButton(
                                          onPressed: busy
                                              ? null
                                              : () => action(() async {
                                                  await repo.operate(
                                                    'aceptar_invitacion',
                                                    {'id': i['id']},
                                                  );
                                                }),
                                          child: const Text('Aceptar'),
                                        ),
                                      ),
                                    ),
                                  if (membershipsLoaded &&
                                      !busy &&
                                      !members.any(
                                        (m) =>
                                            m['usuario_id'] == uid &&
                                            m['is_active'] == true,
                                      ))
                                    Text(
                                      newAccount
                                          ? 'No tienes membresías activas. Registra tu empresa o acepta una invitación.'
                                          : 'No tienes membresías activas. Solicita al administrador que revise tu acceso.',
                                    ),
                                  if (newAccount)
                                    FilledButton(
                                      onPressed: busy || !membershipsLoaded
                                          ? null
                                          : createCompany,
                                      child: const Text('Registrar mi empresa'),
                                    ),
                                  if (newAccount)
                                    const Text(
                                      'El tipo de empresa es una clasificación; no acredita verificación legal. La membresía es independiente de una suscripción comercial.',
                                    ),
                                  AdaptiveClinicalPanels(
                                    minPanelWidth: 280,
                                    children: [
                                      DropdownButtonFormField<String>(
                                        key: ValueKey('empresa-$company'),
                                        initialValue: company,
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Empresa',
                                        ),
                                        items: companies
                                            .map(
                                              (c) => DropdownMenuItem<String>(
                                                value: c['id'],
                                                child: Text(
                                                  '${c['codigo']} · ${c['nombre']}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: busy
                                            ? null
                                            : (v) {
                                                OrganizationRepository.current =
                                                    null;
                                                ref
                                                        .read(
                                                          organizationContextProvider
                                                              .notifier,
                                                        )
                                                        .state =
                                                    null;
                                                setState(() {
                                                  company = v;
                                                  branch = null;
                                                });
                                              },
                                      ),
                                      if (company != null)
                                        DropdownButtonFormField<String>(
                                          key: ValueKey('$company-$branch'),
                                          initialValue: branch,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Sucursal autorizada',
                                          ),
                                          items: branches
                                              .where(
                                                (b) =>
                                                    b['empresa_id'] ==
                                                        company &&
                                                    ownBranches.any(
                                                      (u) =>
                                                          u['sucursal_id'] ==
                                                          b['id'],
                                                    ),
                                              )
                                              .map(
                                                (b) => DropdownMenuItem<String>(
                                                  value: b['id'],
                                                  child: Text(
                                                    b['nombre'],
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: busy
                                              ? null
                                              : (v) {
                                                  if (v != null) {
                                                    chooseBranch(v);
                                                  }
                                                },
                                        ),
                                    ],
                                  ),
                                  if (company != null)
                                    TextButton(
                                      onPressed: reload,
                                      child: const Text(
                                        'Actualizar membresías e invitaciones',
                                      ),
                                    ),
                                ]
                                .map(
                                  (child) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: child,
                                  ),
                                )
                                .toList(),
                      ),
                    ),
                  ),
                if (!developmentPreview && admin) ...[
                  const SizedBox(height: AppTheme.spaceLG),
                  OrganizationManagementSection(
                    key: ValueKey(company),
                    empresaId: company!,
                    sucursalId: branch,
                    clinical: const [
                      'hospital',
                      'clinica',
                      'sanatorio',
                      'laboratorio',
                    ].contains(selected?['tipo']),
                    enabled: !busy,
                    showSites: error.isEmpty,
                    sites: branches
                        .where(
                          (b) =>
                              b['empresa_id'] == company &&
                              b['tipo_sede'] != 'bodega',
                        )
                        .toList(),
                    staffActions: [
                      TextButton(
                        onPressed: busy || baseSchema ? null : invite,
                        child: const Text('Invitar personal'),
                      ),
                      if (ctx?.salud == true)
                        TextButton(
                          onPressed: busy || baseSchema ? null : assignPatient,
                          child: const Text(
                            'Asignar o revocar médico de paciente',
                          ),
                        ),
                      TextButton(
                        onPressed: busy || baseSchema
                            ? null
                            : () => action(() async {
                                final staff = await repo.rows(
                                  'usuarios_empresa',
                                  empresaId: company,
                                );
                                final v = await form(
                                  'Activar o suspender membresía',
                                  ['Usuario', 'Estado'],
                                  choices: {
                                    'Usuario': {
                                      for (final m in staff.where(
                                        (m) => m['usuario_id'] != uid,
                                      ))
                                        m['usuario_id']: m['usuario_id'],
                                    },
                                    'Estado': {
                                      'false': 'Suspender',
                                      'true': 'Activar',
                                    },
                                  },
                                );
                                if (v != null)
                                  await repo.operate('estado_membresia', {
                                    'empresa_id': company,
                                    'usuario_id': v['Usuario'],
                                    'is_active': v['Estado'] == 'true',
                                  });
                              }),
                        child: const Text('Gestionar estado de personal'),
                      ),
                      for (final inv in sentInvitations.where(
                        (i) =>
                            i['empresa_id'] == company &&
                            i['aceptado_en'] == null &&
                            i['revocado'] == false,
                      ))
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Invitación: ${inv['email']}'),
                                Text('Vence ${inv['vence_en']}'),
                                Wrap(
                                  spacing: 12,
                                  children: [
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => action(() async {
                                              await repo.client.functions
                                                  .invoke(
                                                    'send-staff-invitation',
                                                    body: {
                                                      'invitation_id':
                                                          inv['id'],
                                                    },
                                                  );
                                            }),
                                      child: const Text('Reenviar correo'),
                                    ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => action(() async {
                                              await repo.operate(
                                                'revocar_invitacion',
                                                {
                                                  'empresa_id': company,
                                                  'id': inv['id'],
                                                },
                                              );
                                            }),
                                      child: const Text('Revocar invitación'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    settingsActions: [
                      TextButton.icon(
                        onPressed: busy ? null : configureQr,
                        icon: const Icon(Icons.qr_code),
                        label: const Text('Configurar códigos QR'),
                      ),
                      if (const [
                        'hospital',
                        'clinica',
                        'sanatorio',
                        'laboratorio',
                      ].contains(selected?['tipo']))
                        TextButton(
                          onPressed: busy || baseSchema
                              ? null
                              : enableSpecialty,
                          child: const Text('Habilitar especialidad por sede'),
                        ),
                    ],
                    clinicalActions: [
                      if (ctx?.medico == true && clinicEnabled)
                        FilledButton(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            RouteNames.CLINIC_HOME,
                          ),
                          child: const Text('Mis pacientes y consultas'),
                        ),
                      if (clinicEnabled &&
                          ctx?.salud == true &&
                          (ctx?.rol == 'secretaria' || admin))
                        FilledButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const StaffAgendaScreen(),
                            ),
                          ),
                          child: const Text('Registro administrativo y agenda'),
                        ),
                    ],
                    clinicEnabled: clinicEnabled,
                    onChanged: () => reload(refresh: true),
                    onDoctorAssigned: (clinicId) async {
                      await reload(refresh: true);
                      if (mounted && error.isEmpty) {
                        await chooseBranch(clinicId);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
